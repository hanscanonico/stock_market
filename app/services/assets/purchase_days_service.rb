# frozen_string_literal: true

module Assets
  # What a fixed amount invested every month became, by the day of the month it was invested on.
  class PurchaseDaysService
    include Callable
    include ArticleDataQueries

    AMOUNT = 100
    # A later date can fall after the month's last session.
    DAYS = [*1..25, :last].freeze

    Period = Data.define(:years, :values) do
      def paid = years * 12 * AMOUNT
      def best = values.max_by { |_, value| value }.first
      def worst = values.min_by { |_, value| value }.first
      def spread = change(values[best], values[worst])
      def change_from_first(day) = change(values[day], values[DAYS.first])

      private

      def change(value, base) = ((value / base) - 1) * 100
    end
    Result = Data.define(:last_date, :periods)

    def initialize(symbol:, years:)
      @symbol = symbol
      @years = years
    end

    def call
      asset = find_assets([@symbol]).first
      cached("purchase_days", [asset], @symbol, @years) { compute(asset) } if asset
    end

    private

    # The month in progress is left out: some of its dates are still to come.
    def compute(asset)
      bars = contiguous_segments(closes_between(asset, nil, Date.current)).last || []
      bars = bars.take_while { |date, _| date < bars.last.first.beginning_of_month }
      return if bars.empty?

      @dates, @closes = bars.transpose
      periods = periods(whole_months)
      Result.new(last_date: @dates.last, periods: periods) if periods.any?
    end

    def periods(months)
      shares = DAYS.index_with { |day| months.map { |month| AMOUNT / @closes[session(month, day)] } }
      @years.select { |years| years * 12 <= months.size }.map do |years|
        values = shares.transform_values { |bought| bought.first(years * 12).sum * @closes.last }
        Period.new(years: years, values: values)
      end
    end

    # Latest first.
    def whole_months
      months = Array.new(@years.max * 12) { |index| @dates.last.beginning_of_month << index }
      months.take_while { |month| month >= @dates.first }
    end

    def session(month, day)
      return (session_from(month >> 1) || @dates.size) - 1 if day == :last

      session_from(month + (day - 1))
    end

    def session_from(day) = @dates.bsearch_index { |date| date >= day }
  end
end
