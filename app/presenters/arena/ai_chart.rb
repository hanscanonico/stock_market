# frozen_string_literal: true

module Arena
  # The house Claude agents, the Random Monkey and the S&P 500 since the first day they all have a value.
  class AiChart
    RANDOM = "random_monkey"
    STRATEGIES = [*StrategyRegistry.claude_keys, RANDOM].freeze
    MAX_SPAN = 1.year
    MIN_DAYS = 5

    # Nil until the agents share enough days to draw a line.
    def self.build(horizon:, on:)
      chart = new(horizon: horizon, on: on) if on
      chart if chart&.drawable?
    end

    def initialize(horizon:, on:)
      @agents = Agent.active.listed.where(user_id: nil, horizon: horizon, strategy_key: STRATEGIES)
                     .sort_by { |agent| STRATEGIES.index(agent.strategy_key) }
      @curves = EquityCurve.by_agent(@agents.map(&:id), since: on - MAX_SPAN)
    end

    def drawable?
      @agents.any? { |agent| claude?(agent) } && dates.size >= MIN_DAYS
    end

    def since
      dates.first
    end

    def models = claudes.size

    # How many of the Claude agents end above the S&P 500, or below the random one: nil without that line.
    def ahead = ending(:>, market)
    def behind_random = ending(:<, random)

    def data
      lines = growths.map do |agent, points|
        key = agent.strategy_key
        LineChart.line(StrategyRegistry.label_for(key), points, color: LineChart.color_for(key))
      end
      LineChart.payload(dates, [*lines, (LineChart.market(market) if market.any?)].compact)
    end

    def options
      LineChart.options(Charts::NumberFormat::CHANGE)
    end

    private

    # From the first day every agent has a value.
    def dates
      @dates ||= begin
        days = @agents.map { |agent| @curves.fetch(agent.id, []).map(&:first) }
        first_shared = days.reduce(:&)&.min
        first_shared ? days.flatten.uniq.sort.drop_while { |date| date < first_shared } : []
      end
    end

    def claudes = growths.select { |agent, _points| claude?(agent) }.values
    def random = growths.find { |agent, _points| agent.strategy_key == RANDOM }&.last
    def claude?(agent) = StrategyRegistry.claude_keys.include?(agent.strategy_key)
    def growths = @growths ||= @agents.index_with { |agent| growth(@curves[agent.id].to_h) }
    def growth(values) = PriceChange.series(values.values_at(*dates), from: values[since])

    # Empty without a price of the S&P 500.
    def market
      @market ||= Benchmark.live_series(dates).to_h.then { |closes| closes.empty? ? [] : growth(closes) }
    end

    def ending(side, line)
      reference = line&.compact&.last
      claudes.count { |points| points.compact.last.public_send(side, reference) } if reference
    end
  end
end
