# frozen_string_literal: true

module Articles
  # Year-over-year change of the last close of each calendar year; the newest year is year-to-date.
  class CalendarReturnsService
    include Callable
    include ArticleDataQueries

    YEAR_END_SQL = "DISTINCT ON (EXTRACT(YEAR FROM date)) date"
    # The last trading day of a year can fall as early as the 24th around holidays.
    LAST_SESSION_DAY = 24

    Row = Data.define(:year, :change, :ytd)
    Result = Data.define(:as_of, :series, :rows) do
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

    def initialize(symbol:, from_year: nil)
      @symbol = symbol
      @from_year = from_year
    end

    def call
      asset = find_assets([@symbol]).first
      return unless asset

      cached("calendar_returns", [asset], @symbol, @from_year) { compute(asset) }
    end

    private

    def compute(asset)
      year_ends = asset.asset_values.reorder(Arel.sql("EXTRACT(YEAR FROM date), date DESC"))
                       .pluck(Arel.sql(YEAR_END_SQL), :close).map { |date, close| [date, close.to_f] }
      return if year_ends.size < 2

      as_of = year_ends.last.first
      rows = year_ends.each_cons(2).filter_map { |previous, current| row(previous, current, as_of) }
      Result.new(as_of: as_of, series: series_for(asset), rows: rows) if rows.any?
    end

    def row((previous_date, previous), (date, close), as_of)
      return if (@from_year && date.year < @from_year) || !comparable?(previous_date, date, as_of)

      Row.new(year: date.year, change: ((close / previous) - 1) * 100, ytd: date == as_of && unfinished?(date))
    end

    def unfinished?(date)
      date.year == Date.current.year || !year_end?(date)
    end

    # A hole in the history leaves a year without its December close; such a year is dropped, never guessed.
    def comparable?(previous_date, date, as_of)
      previous_date.year == date.year - 1 && year_end?(previous_date) && (year_end?(date) || date == as_of)
    end

    def year_end?(date)
      date >= Date.new(date.year, 12, LAST_SESSION_DAY)
    end
  end
end
