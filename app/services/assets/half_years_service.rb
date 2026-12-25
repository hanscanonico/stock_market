# frozen_string_literal: true

module Assets
  class HalfYearsService
    include Callable
    include ArticleDataQueries
    include FinishedMonths

    # +last_month+ is an April or an October.
    Half = Data.define(:last_month, :before, :close, :change, :complete)
    Result = Data.define(:last_date, :halves)

    def self.last_month_of_half(date)
      month = date.beginning_of_month
      month >>= 1 until CalendarMonthsService::HALVES.value?(month.month)
      month
    end

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("half_years", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset)
      return if bars.empty?

      @closes = month_ends(bars)
      halves = halves_between(half_closes(bars))
      Result.new(last_date: bars.last.first, halves: halves) if halves.any?
    end

    # By the last month of each half.
    def half_closes(bars)
      date, close = bars.last
      finished = @closes.select { |month, _| CalendarMonthsService::HALVES.value?(month.month) }
      finished.merge(self.class.last_month_of_half(date) => close)
    end

    def halves_between(closes)
      closes.filter_map do |month, close|
        before = closes[month << 6]
        next unless before

        Half.new(last_month: month, before: before, close: close, change: change_percent(before, close),
                 complete: @closes.key?(month))
      end
    end
  end
end
