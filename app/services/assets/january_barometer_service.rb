# frozen_string_literal: true

module Assets
  # What the start of each year said of an index, and what the index did from there to the end of the year.
  class JanuaryBarometerService
    include Callable
    include ArticleDataQueries
    include FinishedMonths

    FIRST_SESSIONS = 5
    # No complete set of five sessions ends later in January: a later one means that prices are missing.
    FIRST_SESSIONS_END = 9

    # +change+ is the sign itself, +rest+ the change from there to the end of the year.
    Sign = Data.define(:change, :rest)
    Year = Data.define(:year, :first_sessions, :january, :total)
    Record = Data.define(:up, :down, :any)
    # +under_way+ holds the first sessions of the year and its January until they are over.
    Result = Data.define(:last_date, :years, :first_sessions, :january, :under_way)

    def initialize(symbol:, since:)
      @symbol = symbol
      @since = since
    end

    def call
      asset = find_assets([@symbol]).first
      cached("january_barometer", [asset], @symbol, @since) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset, from: Date.new(@since - 1, 12, 1))
      @closes = month_ends(bars)
      @sessions = bars.group_by { |date, _| date.year }
      years = @sessions.keys.filter_map { |year| build_year(year) }
      return if years.empty?

      Result.new(last_date: bars.last.first, years: years,
                 first_sessions: record(years.filter_map(&:first_sessions)),
                 january: record(years.filter_map(&:january)),
                 under_way: { first_sessions: first_sessions_under_way(bars), january: month_under_way(bars) })
    end

    def first_sessions_under_way(bars)
      SessionWindow.start_of_year(@symbol, bars.last.first, sessions: FIRST_SESSIONS)&.under_way(bars)
    end

    def build_year(year)
      before = @closes[Date.new(year - 1, 12, 1)]
      return if before.nil?

      ending = @closes[Date.new(year, 12, 1)]
      Year.new(year: year, first_sessions: sign(before, first_sessions_close(year), ending),
               january: sign(before, @closes[Date.new(year, 1, 1)], ending), total: change(before, ending))
    end

    def first_sessions_close(year)
      date, close = @sessions[year][FIRST_SESSIONS - 1]
      close if date && date <= Date.new(year, 1, FIRST_SESSIONS_END)
    end

    def sign(before, close, ending)
      Sign.new(change: change(before, close), rest: change(close, ending)) if close
    end

    def record(signs)
      finished = signs.select(&:rest)
      Record.new(up: summary(finished.select { |sign| sign.change.positive? }),
                 down: summary(finished.select { |sign| sign.change.negative? }), any: summary(finished))
    end

    def summary(signs) = ChangeSummary.of(signs.map(&:rest))
    def change(from, to) = (((to / from) - 1) * 100 if from && to)
  end
end
