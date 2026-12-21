# frozen_string_literal: true

module Arena
  # The house Claude agents, the Random Monkey and the S&P 500 since the first day they all have a value.
  class AiChart
    STRATEGIES = LineChart::STRATEGY_COLORS.keys
    MAX_SPAN = 1.year
    MIN_DAYS = 5

    # Nil until the agents share enough days to draw a line.
    def self.build(horizon:, on:)
      chart = new(horizon: horizon, on: on) if on
      chart if chart&.drawable?
    end

    def initialize(horizon:, on:)
      @on = on
      @agents = Agent.active.listed.where(user_id: nil, horizon: horizon, strategy_key: STRATEGIES)
                     .sort_by { |agent| STRATEGIES.index(agent.strategy_key) }
      @curves = EquityCurve.by_agent(@agents.map(&:id), since: on - MAX_SPAN)
    end

    def drawable?
      @agents.any? { |agent| StrategyRegistry.claude_keys.include?(agent.strategy_key) } && dates.size >= MIN_DAYS
    end

    def since
      dates.first
    end

    def data
      lines = @agents.map do |agent|
        LineChart.line(StrategyRegistry.label_for(agent.strategy_key), growth(@curves[agent.id].to_h),
                       color: LineChart::STRATEGY_COLORS.fetch(agent.strategy_key))
      end
      { labels: dates.map { |date| I18n.l(date, format: :session) }, datasets: [*lines, *benchmark_line] }
    end

    def options
      LineChart.options(LineChart::PERCENT)
    end

    private

    # From the first day every agent has a value.
    def dates
      @dates ||= begin
        curves = @agents.map { |agent| @curves.fetch(agent.id, []) }
        starts = curves.map { |curve| curve.dig(0, 0) }
        starts.any?(&:nil?) ? [] : curves.flatten(1).map(&:first).uniq.sort.drop_while { |date| date < starts.max }
      end
    end

    def growth(values)
      entry = values[since]
      dates.map { |date| values[date] && ((values[date] / entry) - 1).to_f.round(4) }
    end

    def benchmark_line
      series = Benchmark.new(from: since, to: @on).series(dates)
      [LineChart.benchmark(I18n.t("arena.benchmark.name"), growth(series.to_h))] if series.any?
    end
  end
end
