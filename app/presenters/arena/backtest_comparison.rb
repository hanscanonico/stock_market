# frozen_string_literal: true

module Arena
  # A backtest beside the one it was changed from. Tests starting together are read up to the last day both reached.
  class BacktestComparison
    Side = Data.define(:backtest, :points) do
      delegate :starts_on, to: :backtest

      def final_value = points.last.last
      def annual_return_pct = EquityCurve.annual_return_pct(points)
      def max_drawdown = EquityCurve.max_drawdown_pct(points)
      def ends_on = points.last.first
    end

    attr_reader :before, :after

    # Nil without two results to compare.
    def self.build(backtest)
      pair = [backtest.origin, backtest]
      new(*pair) if pair.all? { |test| test&.status_succeeded? && test.equity.any? }
    end

    def initialize(origin, backtest)
      curves = [origin, backtest].map { |test| test.equity.map { |date, value| [Date.iso8601(date), value] } }
      @same_start = origin.starts_on == backtest.starts_on
      last_day = curves.map { |points| points.last.first }.min
      curves.each { |points| points.select! { |date, _| date <= last_day } } if @same_start
      @before, @after = [origin, backtest].zip(curves).map { |test, points| Side.new(backtest: test, points: points) }
    end

    def same_start? = @same_start

    # In dollars, over the same days; nil for tests that began on different ones.
    def gap
      (after.final_value - before.final_value).round if same_start?
    end

    def outcome
      return :other_dates unless same_start?
      return :same if gap.zero?

      gap.positive? ? :more : :less
    end
  end
end
