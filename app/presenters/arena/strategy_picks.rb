# frozen_string_literal: true

module Arena
  # Which house strategy picks best: the share of its purchases that did better than the S&P 500, in every round.
  class StrategyPicks
    BASELINE = "random_monkey"
    MIN_MEASURED = 100 # a share of fewer purchases says too little to rank

    # +agent+ plays the shortest rounds of the strategy, or is nil once the strategy is retired.
    Row = Data.define(:outcome, :agent) do
      delegate :strategy_key, :measured, :beat, :gap, :since, to: :outcome

      def name = StrategyRegistry.label_for(strategy_key)
      def description = StrategyRegistry.description_for(strategy_key)

      # Rounded as the page shows it: a lead that rounding hides is no lead.
      def beat_pct = (beat * 100.0 / measured).round
      def baseline? = strategy_key == BASELINE
    end

    def self.build = new

    def rows
      @rows ||= outcomes.select { |outcome| outcome.measured >= MIN_MEASURED }
                        .map { |outcome| Row.new(outcome: outcome, agent: agent_of(outcome.strategy_key)) }
                        .sort_by { |row| [-row.beat_pct, -row.gap] }
    end

    # Without the agent that picks at random, nothing tells a good share from luck.
    def any? = baseline.present? && rivals.any?

    def baseline = rows.find(&:baseline?)
    def rivals = rows.reject(&:baseline?)
    def ahead = rivals.select { |row| row.beat_pct > baseline.beat_pct }
    def measured = rows.sum(&:measured)
    def since = rows.map(&:since).min

    private

    def outcomes
      StrategyOutcomesService.call(round_ids: Round.where(arena_agent_id: agents.map(&:id)).ids)
    end

    def agent_of(strategy_key)
      agents.select { |agent| agent.active? && agent.strategy_key == strategy_key }
            .min_by { |agent| Agent::HORIZONS.index(agent.horizon) || Agent::HORIZONS.size }
    end

    def agents
      @agents ||= Agent.listed.where(user_id: nil).to_a
    end
  end
end
