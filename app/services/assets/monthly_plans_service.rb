# frozen_string_literal: true

module Assets
  class MonthlyPlansService
    include Callable
    include ArticleDataQueries
    include FinishedMonths

    AMOUNT = 100
    YEARS = [10, 20, 30].freeze

    Plan = Data.define(:from, :to, :value)
    # Every finished plan of one length, one starting each month.
    Period = Data.define(:years, :total, :losing, :worst, :median, :best) do
      def paid = years * 12 * AMOUNT
    end
    Start = Data.define(:year, :paid, :value) do
      def gain = (((value / paid) - 1) * 100).round
    end
    Result = Data.define(:last_date, :periods, :starts)

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("monthly_plans", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset)
      return if bars.empty?

      buy(bars)
      @ends = month_ends(bars)
      last_date, @last_close = bars.last
      Result.new(last_date: last_date, periods: YEARS.filter_map { |years| period(years) }, starts: starts)
    end

    # The first month is left out when the history starts after its first days.
    def buy(bars)
      first_bars = bars.reverse.to_h { |date, close| [date.beginning_of_month, [date, close]] }.sort
      first_bars.shift if first_bars.first.last.first.day > START_TOLERANCE_DAYS
      @months = first_bars.map(&:first)
      @bought = first_bars.reduce([0.0]) { |sums, (_, (_, close))| [*sums, sums.last + (AMOUNT / close)] }
    end

    def period(years)
      plans = plans_over(years * 12).sort_by(&:value)
      return if plans.empty?

      losing = plans.count { |plan| plan.value < years * 12 * AMOUNT }
      Period.new(years: years, total: plans.size, losing: losing, worst: plans.first, best: plans.last,
                 median: median(plans.map(&:value)))
    end

    # Valued at the last close of their last month.
    def plans_over(length)
      @months.each_cons(length).with_index.filter_map do |months, index|
        close = @ends[months.last]
        Plan.new(from: months.first, to: months.last, value: shares(index, length) * close) if close
      end
    end

    def starts
      januaries = @months.each_index.select { |index| @months[index].month == 1 }
      januaries.map do |index|
        length = @months.size - index
        Start.new(year: @months[index].year, paid: length * AMOUNT, value: shares(index, length) * @last_close)
      end
    end

    def shares(index, length) = @bought[index + length] - @bought[index]

    def median(sorted)
      middle = sorted.size / 2
      sorted.size.odd? ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2
    end
  end
end
