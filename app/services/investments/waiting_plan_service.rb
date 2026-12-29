# frozen_string_literal: true

module Investments
  # A plan whose payments wait in cash, without interest, for a close well below the highest so far.
  class WaitingPlanService
    include Callable

    FALL_PERCENT = 10

    Holding = Data.define(:shares, :cash) do
      def worth(price) = cash + (shares * price)
    end

    # +bars+ are all those up to the end, oldest first, and +dates+ the days of the payments.
    def initialize(bars:, dates:, amount:)
      @bars = bars
      @pending = dates.dup
      @amount = amount
    end

    def call
      highest = cash = shares = 0.0
      @bars.each.with_index(1) do |bar, following|
        highest = [highest, bar.close].max
        cash += @amount * payments_before(@bars[following]&.date)
        next if cash.zero? || bar.close.zero? || bar.close > low_enough(highest)

        shares += cash / bar.close
        cash = 0.0
      end
      Holding.new(shares: shares, cash: cash)
    end

    private

    # A payment on a day without trading counts at the close before it, as in the plan that doesn't wait.
    def payments_before(date)
      @pending.shift(@pending.take_while { |payment| date.nil? || payment < date }.size).size
    end

    def low_enough(highest) = highest * (100 - FALL_PERCENT) / 100
  end
end
