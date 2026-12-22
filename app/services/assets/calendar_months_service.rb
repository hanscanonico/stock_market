# frozen_string_literal: true

module Assets
  # How an index did in each month of the calendar, in each half of the year and over each turn of the year.
  class CalendarMonthsService
    include Callable
    include ArticleDataQueries
    include FinishedMonths

    RECENT_YEARS = 20
    # The last month of each six-month half.
    HALVES = { november_to_april: 4, may_to_october: 10 }.freeze
    RALLY_SESSIONS = { december: 5, january: 2 }.freeze
    # No complete window spans more days, from the close before it to its last session.
    RALLY_DAYS = 14
    # The CAC 40's prices lack sessions at the turn of several years up to 2015.
    WINTERS = 10

    Row = Data.define(:all_years, :recent_years)
    Result = Data.define(:first_month, :last_month, :months, :halves, :rallies)

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("calendar_months", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = contiguous_segments(closes_between(asset, nil, Date.current)).last || []
      @sessions = bars.group_by { |date, _| date.beginning_of_month }
      @closes = month_ends(bars)
      return if @closes.size <= 12

      Result.new(first_month: @closes.keys.second, last_month: @closes.keys.last,
                 months: (1..12).index_with { |month| row(changes_to(month, 1)) },
                 halves: HALVES.transform_values { |month| row(changes_to(month, 6)) },
                 rallies: rallies)
    end

    def changes_to(last_month, length)
      @closes.filter_map do |month, close|
        before = @closes[month << length] if month.month == last_month
        change(before, close) if before
      end
    end

    # By the year each one starts in.
    def rallies
      @rallies ||= begin
        decembers = @sessions.keys.select { |month| month.month == 12 }
        decembers.to_h { |december| [december.year, rally(december)] }.compact.to_a.last(WINTERS).to_h
      end
    end

    def rally(december)
      from = @sessions[december][-RALLY_SESSIONS[:december] - 1]
      to = @sessions.fetch(december >> 1, [])[RALLY_SESSIONS[:january] - 1]
      change(from.last, to.last) if from && to && to.first - from.first <= RALLY_DAYS
    end

    def row(changes)
      Row.new(all_years: ChangeSummary.of(changes), recent_years: ChangeSummary.of(changes.last(RECENT_YEARS)))
    end

    def change(from, to) = ((to / from) - 1) * 100
  end
end
