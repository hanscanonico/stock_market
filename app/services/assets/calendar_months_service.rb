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
    # No complete window spans more days, from the close before it to its last session.
    RALLY_DAYS = 14
    # The CAC 40's prices lack sessions at the turn of several years up to 2015.
    WINTERS = 10

    Row = Data.define(:all_years, :recent_years)
    Result = Data.define(:last_date, :first_month, :last_month, :months, :halves, :rallies, :month_under_way,
                         :rally_under_way)

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("calendar_months", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset)
      @sessions = bars.group_by { |date, _| date.beginning_of_month }
      @closes = month_ends(bars)
      return if @closes.size <= 12

      Result.new(last_date: bars.last.first, first_month: @closes.keys.second, last_month: @closes.keys.last,
                 months: (1..12).index_with { |month| row(changes_to(month, 1)) },
                 halves: HALVES.transform_values { |month| row(changes_to(month, 6)) },
                 rallies: rallies, month_under_way: month_under_way(bars),
                 rally_under_way: SessionWindow.year_end_rally(@symbol, bars.last.first)&.under_way(bars))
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
      from = @sessions[december][-SessionWindow::RALLY[:december] - 1]
      to = @sessions.fetch(december >> 1, [])[SessionWindow::RALLY[:january] - 1]
      change(from.last, to.last) if from && to && to.first - from.first <= RALLY_DAYS
    end

    def row(changes)
      Row.new(all_years: ChangeSummary.of(changes), recent_years: ChangeSummary.of(changes.last(RECENT_YEARS)))
    end

    def change(from, to) = ((to / from) - 1) * 100
  end
end
