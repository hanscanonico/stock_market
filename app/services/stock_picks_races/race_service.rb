# frozen_string_literal: true

module StockPicksRaces
  # Every line of a year's race, bought at the last close of the year before and held, dividends included (ADR 0060).
  class RaceService
    include Callable
    include CachedUntilStockSync

    # Stored closes take in dividends, as this fund does; the index leaves them out.
    INDEX = "SPY"
    BONDS = "AGG"
    PRICE_INDEX = "^GSPC"
    SECTOR_FUNDS = Markets::PeriodService::GROUPS.fetch(:sectors)
    MEMBERS = 10
    DRAWS = 1_000
    # A year's last session can be a week before December 31.
    MAX_AGE = 7
    # A symbol this far behind the race's session has stopped trading, as in Assets::GroupSession.
    STOPPED_AFTER = Assets::GroupSession::MAX_LAG

    Holding = Data.define(:symbol, :weight, :change)

    # +points+ follow the race's days: the change in % at each close, nil before every holding has a price to start.
    Line = Data.define(:key, :kind, :list, :holdings, :points) do
      def change
        return if holdings.empty? || holdings.any? { it.change.nil? }

        holdings.sum { it.weight * it.change } / holdings.sum(&:weight)
      end

      def best_first = holdings.sort_by { [-(it.change || -Float::INFINITY), it.symbol] }
    end

    # What 1,000 lists of ten members drawn at random made, lowest first.
    Draws = Data.define(:changes) do
      def middle = Median.of(changes)
      def low = changes[(changes.size * 0.05).floor]
      def high = changes[(changes.size * 0.95).ceil - 1]
      def beaten_share(change) = changes.count { it < change } * 100.0 / changes.size
    end

    # +as_of+ is nil until the year's first close. Rules rank the year before at +ranked_on+, its last close if stored.
    Race = Data.define(:as_of, :finished, :ranked_on, :provisional, :days, :lines, :draws, :forecast) do
      def begun? = !as_of.nil?
      def line(key) = lines.find { it.key == key }
    end

    def initialize(year:, session:)
      @year = year
      @session = session
    end

    def call
      return unless date

      cache_until_stock_sync("stock_picks_race", @year, date, funds_synced_at, DIGEST, DogsOfTheDowLists::DIGEST) do
        Race.new(as_of: as_of, finished: settled?(@year), ranked_on: ranked_on,
                 provisional: !settled?(@year - 1), days: days, lines: lines, draws: draws, forecast: forecast)
      end
    end

    private

    def date = @session.date
    def last_finished_year = @last_finished_year ||= @session.last_finished_year
    def closed?(year) = year <= last_finished_year
    def start = Date.new(@year - 1, 12, 31)

    # The funds' closes come in a sync of their own.
    def funds_synced_at = AssetSyncRun.status_completed.where(category: "etf").maximum(:finished_at)&.to_i

    # Once every symbol the race holds or ranks has the year's last close; one still behind by then has stopped trading
    # when the next year has had a session (ADR 0060).
    def settled?(year)
      closed?(year) && (date.year > year || tracked_dates.all? { |day| day >= date || day < date - STOPPED_AFTER })
    end

    def tracked_dates
      symbols = [*StockPicksRaces.members_at_end_of(@year - 1), *SECTOR_FUNDS, INDEX, BONDS,
                 *StockPicksRaces.lists_of(@year).flat_map(&:symbols), *DogsOfTheDowLists::LISTS[@year]&.symbols]
      symbols.uniq.reject { AssetTakeover.closed(it, on: date) }.filter_map { assets.dig(it, 2) }
    end

    def as_of
      return @as_of if defined?(@as_of)

      @as_of = closed?(@year) ? Date.new(@year, 12, 31) : (date if date.year == @year)
    end

    def ranked_on
      return Date.new(@year - 1, 12, 31) if closed?(@year - 1)

      date if date.year == @year - 1
    end

    def lines
      @lines ||= [*StockPicksRaces.lists_of(@year).map { line(it.key, :list, it.weights, list: it) },
                  line("sp500", :index, { INDEX => 1 }), dogs, *rules].compact.reject { it.holdings.empty? }
    end

    def line(key, kind, weights, list: nil, holdings: nil)
      holdings ||= weights.map { |symbol, weight| Holding.new(symbol, weight.to_f, (changes[symbol]&.last if as_of)) }
      Line.new(key: key, kind: kind, list: list, holdings: holdings, points: points(weights))
    end

    def dogs
      return unless dogs_year

      line("dogs", :dogs, dogs_year.dogs.to_h { [it.symbol, 1] },
           holdings: dogs_year.dogs.map { Holding.new(it.symbol, 1.0, (it.change if as_of)) })
    end

    def dogs_year
      return @dogs_year if defined?(@dogs_year)

      @dogs_year = DogsOfTheDow::YearsService.call(session: @session).find { it.year == @year }
    end

    def rules
      return [] unless ranked_on

      [line("best_members", :best_members, best_members.index_with(1)),
       line("worst_members", :worst_members, worst_members.index_with(1)),
       *sectors.map { |kind, symbol| line(kind.to_s, kind, { symbol => 1 }) },
       line("sixty_forty", :sixty_forty, { INDEX => 60, BONDS => 40 })]
    end

    def best_members = ranked_members.first(MEMBERS)
    def worst_members = ranked_members.last(MEMBERS).reverse
    def ranked_members = @ranked_members ||= ranked(StockPicksRaces.members_at_end_of(@year - 1))

    def sectors
      @sectors ||= ranked(SECTOR_FUNDS).then { it.any? ? { best_sector: it.first, worst_sector: it.last } : {} }
    end

    # The symbols with a change over the year before, best first.
    def ranked(symbols)
      before = Date.new(@year - 2, 12, 31)
      closes = Assets::Value.closes_at_each([before, ranked_on], asset_ids: ids_of(symbols), max_age: MAX_AGE)
      found = symbols.filter_map do |symbol|
        first, last = [before, ranked_on].map { closes[it][asset_ids[symbol]]&.to_f }
        [symbol, (last / first) - 1] if first && last
      end
      found.sort_by { |symbol, change| [-change, symbol] }.map(&:first)
    end

    def days
      return [] unless as_of

      @days ||= (series[INDEX] || []).map(&:first).select { start < it && it <= as_of }
    end

    # Each day's change in %, from the line's closes.
    def points(weights)
      return [] unless as_of && weights.any? && weights.keys.all? { changes[it] }

      total = weights.values.sum(&:to_f)
      days.each_index.map { |i| weights.sum { |symbol, weight| weight.to_f * changes[symbol][i] } / total }
    end

    # { symbol => [change in % at each day] }, for those with a close to start from.
    def changes
      @changes ||= series.filter_map do |symbol, closes|
        first = closes.rfind { |day, _| day <= start && day > start - MAX_AGE }&.last
        [symbol, values(symbol, closes).map { ((it / first) - 1) * 100 }] if first
      end.to_h
    end

    # At each day, the last close up to it. A company bought for cash is worth the deal's price from its closing day.
    def values(symbol, closes)
      takeover = AssetTakeover::REGISTRY[symbol]
      paid = takeover.cash_per_share.to_f * usd_rate(symbol, takeover.closed_on) if takeover
      index = 0
      days.map do |day|
        next paid if takeover&.closed_by?(day)

        index += 1 while index + 1 < closes.size && closes[index + 1].first <= day
        closes[index].last
      end
    end

    # { symbol => [[date, close in dollars]] } over the year, oldest first.
    def series
      @series ||= begin
        symbols = (lines_symbols + [INDEX]).uniq
        rows = Assets::Value.where(asset_id: ids_of(symbols), date: (start - MAX_AGE)..(as_of || start))
                            .order(:date).pluck(:asset_id, :date, :close)
        by_id = rows.group_by(&:first).transform_values { |found| found.map { |_, day, close| [day, close.to_f] } }
        symbols.filter_map { |symbol| by_id[asset_ids[symbol]]&.then { [symbol, in_dollars(symbol, it)] } }.to_h
      end
    end

    def lines_symbols
      [*StockPicksRaces.lists_of(@year).flat_map(&:symbols), BONDS, *dogs_year&.dogs&.map(&:symbol),
       *(best_members + worst_members + sectors.values if ranked_on)]
    end

    def in_dollars(symbol, closes)
      return closes unless foreign?(symbol)

      closes.filter_map { |day, close| usd_rate(symbol, day)&.then { [day, close * it] } }
    end

    def foreign?(symbol) = currencies[symbol].present? && currencies[symbol] != "USD"

    def usd_rate(symbol, day)
      foreign?(symbol) ? fx_rates.rates([currencies[symbol]], on: day)[currencies[symbol]] : 1.0
    end

    def fx_rates
      @fx_rates ||= Arena::Replay::FxRates.new(currencies.values.compact.uniq, ends_on: as_of || start)
    end

    # What 1,000 lists of ten of the year's starting members made, from one draw the year seeds.
    def draws
      return unless as_of && member_changes.size >= MEMBERS

      Draws.new(changes: draw_lists.map { |list| list.sum { member_changes[it] } / MEMBERS }.sort)
    end

    # The same lists at every close: only a member without a price at the start can change them.
    def draw_lists
      @draw_lists ||= begin
        random = Random.new(@year)
        symbols = member_changes.keys
        Array.new(DRAWS) { symbols.sample(MEMBERS, random: random) }
      end
    end

    def member_changes
      @member_changes ||= begin
        members = StockPicksRaces.members_at_end_of(@year - 1).sort
        first = closes_on(start, members, MAX_AGE)
        last = closes_on(as_of, members, (as_of - start).to_i)
        members.filter_map do |symbol|
          finish = AssetTakeover.closed(symbol, on: as_of)&.cash_per_share || last[asset_ids[symbol]]
          from = first[asset_ids[symbol]]
          [symbol, ((finish / from) - 1).to_f * 100] if from && finish
        end.to_h
      end
    end

    def closes_on(day, symbols, max_age)
      Assets::Value.closes_at_each([day], asset_ids: ids_of(symbols), max_age: max_age)[day]
    end

    # The banks' average target for the year's end, in % from the index's last close of the year before.
    def forecast
      level = WallStreetTargets.forecasts.find { it.year == @year }&.level
      return unless level && closed?(@year - 1)

      close = Assets::Value.closes_at(start, asset_ids: ids_of([PRICE_INDEX]), max_age: MAX_AGE)[asset_ids[PRICE_INDEX]]
      WallStreetForecasts::IndexPage.change(level, close.to_f) if close
    end

    def ids_of(symbols) = symbols.filter_map { asset_ids[it] }

    def asset_ids = @asset_ids ||= assets.transform_values(&:first)
    def currencies = @currencies ||= assets.transform_values(&:second)

    def assets
      @assets ||= begin
        symbols = [*StockPicksRaces.members_at_end_of(@year - 1), *SECTOR_FUNDS, INDEX, BONDS, PRICE_INDEX,
                   *StockPicksRaces.lists_of(@year).flat_map(&:symbols), *DogsOfTheDowLists.symbols]
        Asset.where(symbol: symbols.uniq).pluck(:symbol, :id, :currency, :current_price_date)
             .to_h { |symbol, *rest| [symbol, rest] }
      end
    end
  end
end
