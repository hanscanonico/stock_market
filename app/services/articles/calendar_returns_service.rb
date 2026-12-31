# frozen_string_literal: true

module Articles
  # Year-over-year change of the last close of each calendar year; the newest year is year-to-date.
  class CalendarReturnsService
    include Callable
    include ArticleDataQueries

    YEAR_END_SQL = "DISTINCT ON (EXTRACT(YEAR FROM date)) date"
    # The last trading day of a year can fall as early as the 24th around holidays.
    LAST_SESSION_DAY = 24

    # +close+ is the year's last, or the newest of a year under way.
    Row = Data.define(:year, :change, :ytd, :close)
    Result = Data.define(:as_of, :series, :rows) do
      def chart = Charts::Columns.new(rows.index_with { |row| [row.change] })

      def full_years
        rows.reject(&:ytd)
      end

      def best
        full_years.max_by(&:change)
      end

      def worst
        full_years.min_by(&:change)
      end

      def positive_count
        full_years.count { |row| row.change.positive? }
      end
    end

    # +currency+ restates the closes in another one.
    def initialize(symbol:, from_year: nil, currency: nil)
      @symbol = symbol
      @from_year = from_year
      @currency = currency
    end

    def call
      asset, = find_assets([@symbol])
      return unless asset

      pair, @inverted = Assets::ForeignExchange.pair_between(from: asset.currency, to: @currency) if @currency
      return if @currency && pair.nil?

      assets = [asset, pair&.asset].compact
      cached("calendar_returns", assets, @symbol, @currency, @from_year) { compute(*assets) }
    end

    private

    def compute(asset, rate = nil)
      year_ends = asset.asset_values.reorder(Arel.sql("EXTRACT(YEAR FROM date), date DESC"))
                       .pluck(Arel.sql(YEAR_END_SQL), :close)
                       .map { |date, close| official.fetch(date.year, [date, close.to_f]) }
      year_ends = converted(year_ends, rate) if rate
      return if year_ends.size < 2

      as_of = year_ends.last.first
      rows = year_ends.each_cons(2).filter_map { |previous, current| row(previous, current, as_of) }
      Result.new(as_of: as_of, series: series_for(asset), rows: rows) if rows.any?
    end

    def official = @official ||= OfficialYearEnds.for(@symbol)

    def converted(closes, rate)
      closes.filter_map do |date, close|
        quoted_on, quoted = close_near(rate, date)
        [quoted_on, @inverted ? close / quoted : close * quoted] if quoted
      end
    end

    def row((previous_date, previous), (date, close), as_of)
      return if (@from_year && date.year < @from_year) || !comparable?(previous_date, date, as_of)

      Row.new(year: date.year, change: change_percent(previous, close), ytd: date == as_of && unfinished?(date),
              close: close)
    end

    # On January 1 some assets still wait for the last close of the year.
    def unfinished?(date) = date < date.end_of_year.next_day.prev_weekday

    # A hole in the history leaves a year without its December close; such a year is dropped, never guessed.
    def comparable?(previous_date, date, as_of)
      previous_date.year == date.year - 1 && year_end?(previous_date) && (year_end?(date) || date == as_of)
    end

    def year_end?(date)
      date >= Date.new(date.year, 12, LAST_SESSION_DAY)
    end
  end
end
