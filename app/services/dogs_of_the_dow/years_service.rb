# frozen_string_literal: true

module DogsOfTheDow
  # What the ten of each year made next to a Dow fund, dividends included, up to the newest +session+ of the Dow.
  class YearsService
    include Callable
    include CachedUntilStockSync

    # Stored closes take in dividends, as this fund does; the index leaves them out.
    FUND = "DIA"
    DRAWS = 1_000
    # A year's last session can be a week before December 31.
    MAX_AGE = 7

    Dog = Data.define(:symbol, :yield, :change)
    # +as_of+ is nil until the year's first close. +ranked_on+ is the close a list not published yet was ranked at.
    Year = Data.define(:year, :dogs, :fund, :beaten_share, :as_of, :finished, :ranked_on, :provisional) do
      def begun? = !as_of.nil?
      def average = (dogs.sum(&:change) / dogs.size if begun? && dogs.all?(&:change))
      def compared? = !average.nil? && !fund.nil?
      def ahead? = compared? && average > fund
    end

    def initialize(session:)
      @session = session
    end

    def call
      return [] unless date

      cache_until_stock_sync("dogs_of_the_dow", date, DogsOfTheDowLists::DIGEST) do
        DogsOfTheDowLists::LISTS.values.select { it.year <= date.year + 1 }.filter_map { year(it) }
      end
    end

    private

    def date = @session.date
    def last_finished_year = @last_finished_year ||= @session.last_finished_year
    def finished?(year) = year <= last_finished_year

    def year(list)
      ranked_on = ranking_date(list.year) unless list.published?
      dogs = list.published? ? list.yields : ranked(list, ranked_on)
      return if dogs.nil?

      as_of = as_of(list.year)
      changes = changes(list, as_of)
      picked = dogs.map { |symbol, yielded| Dog.new(symbol, yielded.to_f, changes[symbol]) }
      built = Year.new(year: list.year, dogs: picked, fund: changes[FUND], beaten_share: nil, as_of: as_of,
                       finished: finished?(list.year), ranked_on: ranked_on,
                       provisional: !list.published? && !finished?(list.year - 1))
      built.with(beaten_share: beaten_share(list, changes, built.average))
    end

    def ranking_date(year)
      return NewYorkSession.last_trading_day(Date.new(year - 1, 12, 31)) if finished?(year - 1)

      date if date.year == year - 1
    end

    def as_of(year) = finished?(year) ? Date.new(year, 12, 31) : (date if date.year == year)

    # { symbol => change in % } from the last close of the year before, nil for a member without both closes.
    def changes(list, as_of)
      return {} unless as_of

      start, finish = closes.values_at(Date.new(list.year - 1, 12, 31), as_of)
      found = (list.symbols | [FUND]).to_h do |symbol|
        id = asset_ids[symbol]
        [symbol, (((finish[id] / start[id]) - 1) * 100 if finish[id] && start[id])]
      end
      found.merge(DogsOfTheDowLists::UNLISTED.transform_values { it.change(list.year) if finished?(list.year) }.compact)
    end

    # How many of DRAWS tens drawn from the year's thirty, by the same rule each time, made less than the dogs.
    def beaten_share(list, changes, average)
      drawn = list.thirty.map { changes[it] }
      return if average.nil? || drawn.any?(&:nil?)

      random = Random.new(list.year)
      DRAWS.times.count do
        drawn.sample(DogsOfTheDowLists::SIZE, random: random).sum / DogsOfTheDowLists::SIZE < average
      end *
        100.0 / DRAWS
    end

    # { symbol => yield } of the ten highest, or nil while a member that pays has no close to rank it at.
    def ranked(list, on)
      closes = quoted_closes(list.thirty.filter_map { asset_ids[it] }, on)
      yields = list.dividends.to_h do |symbol, annual|
        close = closes[asset_ids[symbol]]
        [symbol, (annual.to_f / close * 100 if close)]
      end
      return if yields.any? { |symbol, yielded| yielded.nil? && list.dividends[symbol].positive? }

      yields.compact.sort_by { |symbol, yielded| [-yielded, symbol] }.first(DogsOfTheDowLists::SIZE).to_h
    end

    # { asset_id => close of the last bar up to +on+ } at the price of that day: later dividends and splits rescaled it.
    def quoted_closes(ids, on)
      Assets::Value.where(asset_id: ids, date: (on - MAX_AGE)..).order(date: :desc)
                   .pluck(:asset_id, :date, :close, :dividends, :stock_splits)
                   .map { |id, day, close, *events| [id, day, close.to_f, *events] }.group_by(&:first)
                   .transform_values { quoted_close(it, on) }.compact
    end

    def quoted_close(bars, on)
      undone = split = 1.0
      paid = 0
      bars.each do |_id, day, close, dividend, stock_split|
        undone *= 1 + (paid / (close * undone)) if paid.positive?
        return close * undone * split if day <= on

        paid = dividend.to_f
        split *= stock_split.to_f if stock_split.to_f.positive?
      end
      nil
    end

    def closes
      dates = DogsOfTheDowLists::LISTS.keys.flat_map { [Date.new(it - 1, 12, 31), as_of(it)] }.compact
      @closes ||= Assets::Value.closes_at_each(dates, asset_ids: asset_ids.values, max_age: MAX_AGE)
                               .transform_values { |closes| closes.transform_values(&:to_f) }
    end

    def asset_ids = @asset_ids ||= Asset.where(symbol: DogsOfTheDowLists.symbols + [FUND]).pluck(:symbol, :id).to_h
  end
end
