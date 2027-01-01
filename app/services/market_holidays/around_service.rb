# frozen_string_literal: true

module MarketHolidays
  # What the S&P 500 did on the session before and the session after each closing day of New York, beside any session
  # (docs/adr/0072-stock-market-holidays.md).
  class AroundService
    include Callable
    include ArticleDataQueries
    include BesideAnyDay

    SYMBOL = "^GSPC"
    FIRST_YEAR = 1950
    # Sessions rose more often before closing days up to 1989 than since.
    SPLIT_YEAR = 1990
    PERIODS = { all: FIRST_YEAR.., early: FIRST_YEAR...SPLIT_YEAR, late: SPLIT_YEAR.. }.freeze
    DRAWS = 10_000

    # +before+ and +after+: the change of the session before and of the session after, in %.
    Case = Data.define(:holiday, :date, :before, :after)
    # +any+: { period => EventOutcome of every session }; +chance+: MarketEvents::Chance of the sessions before since
    # SPLIT_YEAR; +left_out+: [holiday, date] of those shut with the day next to them, whose sessions are another's.
    Result = Data.define(:as_of, :cases, :left_out, :any, :chance) do
      def first_date = cases.first.date

      def cases_in(period, holiday = nil)
        years = PERIODS.fetch(period)
        cases.select { |found| years.cover?(found.date.year) && (holiday.nil? || found.holiday == holiday) }
      end

      def outcome(period, side, holiday = nil) = EventOutcome.of(cases_in(period, holiday).map(&side))
    end

    def initialize
      @asset = Asset.find_by(symbol: SYMBOL)
    end

    def call
      cached("market_holidays", [@asset]) { compute } if @asset
    end

    private

    def compute
      bars = closes
      return if bars.size < 3

      changes = bars.each_cons(2).to_h { |(_, before), (date, close)| [date, change_percent(before, close)] }
      found, left_out = closing_days(bars).partition { |_, _, after| alone?(bars, after) }
      cases = found.map { |holiday, date, after| around(bars, changes, holiday, date, after) }
      return if cases.empty?

      any = by_period(changes)
      Result.new(as_of: bars.last.first, cases: cases, left_out: left_out.map { |holiday, date, _| [holiday, date] },
                 any: any.transform_values { EventOutcome.of(it) }, chance: late_chance(cases, any.fetch(:late)))
    end

    def late_chance(cases, ordinary)
      before = cases.select { PERIODS.fetch(:late).cover?(it.date.year) }.map(&:before)
      chance(before, ordinary, RISE_SHARE, 1, DRAWS)
    end

    def closes
      closes_since_last_hole(@asset, from: Date.new(FIRST_YEAR - 1, 12, 1)).select { |_, close| close.positive? }
    end

    def by_period(changes)
      PERIODS.transform_values { |years| changes.filter_map { |date, change| change if years.cover?(date.year) } }
    end

    # [holiday, date, index of the session after] of each closing day with closes on both sides.
    def closing_days(bars)
      dates = bars.to_h { |date, _| [date, true] }
      years = [bars.second.first.year, FIRST_YEAR].max..bars.last.first.year
      years.flat_map { |year| NewYorkHolidayRules.on(year).to_a }.filter_map do |holiday, date|
        after = bars.bsearch_index { |day, _| day > date }
        [holiday, date, after] unless dates[date] || after.nil? || after < 2
      end
    end

    # No other weekday without a close between the session before and the one after.
    def alone?(bars, after) = ((bars[after - 1].first + 1)...bars[after].first).one?(&:on_weekday?)

    def around(bars, changes, holiday, date, after)
      Case.new(holiday: holiday, date: date, before: changes[bars[after - 1].first], after: changes[bars[after].first])
    end

    def random = @random ||= Random.new(Zlib.crc32("#{SYMBOL}/market-holidays"))
  end
end
