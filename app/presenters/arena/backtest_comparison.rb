# frozen_string_literal: true

module Arena
  # A backtest beside the one it was changed from. Tests starting together are read up to the last day both reached.
  class BacktestComparison
    Side = Data.define(:backtest, :last_day, :points) do
      delegate :starts_on, to: :backtest

      def self.build(backtest)
        points = backtest.equity.map { |date, value| [Date.iso8601(date), value] }
        new(backtest: backtest, last_day: points.last&.first, points: points)
      end

      def up_to(day) = with(points: points.select { |date, _| date <= day })
      def final_value = points.last.last
      def annual_return_pct = EquityCurve.annual_return_pct(points)
      def max_drawdown = EquityCurve.max_drawdown_pct(points)
      def reached = points.last.first
    end

    attr_reader :before, :after

    # Nil without two results to compare.
    def self.build(backtest)
      return if backtest.origin_id.nil? || !backtest.status_succeeded?

      origin = Backtest.status_succeeded.without_series.select(:equity).find_by(id: backtest.origin_id)
      comparison = new(origin, backtest) if origin
      comparison if comparison&.sides&.all? { |side| side.points.many? }
    end

    def initialize(origin, backtest)
      @same_start = origin.starts_on == backtest.starts_on
      @before, @after = [origin, backtest].map { |test| Side.build(test) }
      return unless @same_start

      shared = sides.filter_map(&:last_day).min
      @before, @after = sides.map { |side| side.up_to(shared) }
    end

    def sides = [before, after]
    def same_dates? = @same_start && !cut?

    # One test goes on after the last day they share, and the table stops there.
    def cut? = @same_start && before.last_day != after.last_day

    def annual? = sides.all?(&:annual_return_pct)

    # In dollars, over the same days; nil for tests that began on different ones.
    def gap
      (after.final_value - before.final_value).round if @same_start
    end

    def outcome
      return annual? ? :other_dates : :other_dates_short unless @same_start
      return :same if gap.zero?

      gap.positive? ? :more : :less
    end
  end
end
