# frozen_string_literal: true

module Arena
  # The Claude agents' record against the S&P 500, beside the agent that picks at random in the same rounds.
  class ClaudePage
    BASELINE = "random_monkey"
    HORIZON = LeaderboardPage::DEFAULT_HORIZON
    NEWEST = ->(scope, **) { [nil, scope.limit(1).to_a] }

    Tally = Data.define(:agents, :rounds) do
      def name = StrategyRegistry.label_for(agents.first.strategy_key)
      def finished = rounds.size
      def beaten = rounds.count { |round| round.edge_pct.positive? }
      def average_edge = (rounds.sum(&:edge_pct) / finished if rounds.any?)
    end

    def self.build = new

    def tallies
      @tallies ||= [*StrategyRegistry.claude_keys, BASELINE].filter_map do |key|
        agents = agents_by_strategy[key]
        Tally.new(agents: agents, rounds: comparable_rounds.values_at(*agents.map(&:id)).flatten.compact) if agents
      end
    end

    def claude
      @claude ||= Tally.new(agents: claude_agents, rounds: claude_rounds)
    end

    def baseline
      tallies.find { |tally| tally.agents.first.strategy_key == BASELINE }
    end

    def finished? = claude.finished.positive?

    def since
      claude_rounds.map(&:started_on).min
    end

    def verdict
      %w[level ahead behind][(claude.beaten * 2) <=> claude.finished]
    end

    def chart
      return @chart if defined?(@chart)

      on = Asset.newest_price_date
      @chart = on && AiChart.build(horizon: HORIZON, on: on)
    end

    # A page per model that has decided something, holding only its newest decision.
    def deciders
      @deciders ||= claude_agents.select { |agent| agent.horizon == HORIZON }
                                 .map { |agent| AgentPage.new(agent: agent, paginate: NEWEST) }
                                 .select { |page| page.decisions.any? }
    end

    def guide = Article.find("ai-trading-agents")

    def slippage_range_bps
      FeeSchedule::SCHEDULE.values.map(&:slippage_bps).minmax
    end

    private

    def agents_by_strategy
      @agents_by_strategy ||= Agent.active.listed
                                   .where(user_id: nil, strategy_key: [*StrategyRegistry.claude_keys, BASELINE])
                                   .sort_by { |agent| Agent::HORIZONS.index(agent.horizon) }.group_by(&:strategy_key)
    end

    def claude_agents
      agents_by_strategy.values_at(*StrategyRegistry.claude_keys).flatten.compact
    end

    def claude_rounds
      comparable_rounds.values_at(*claude_agents.map(&:id)).flatten.compact
    end

    # { agent_id => its settled rounds }, only those that at least one Claude agent played too.
    def comparable_rounds
      @comparable_rounds ||= begin
        settled = Round.status_settled.where(agent: agents_by_strategy.values.flatten)
                       .where.not(return_pct: nil).where.not(benchmark_return_pct: nil)
        played = settled.where(agent: claude_agents).distinct.pluck(:horizon, :ends_on).to_set
        settled.select { |round| played.include?([round.horizon, round.ends_on]) }.group_by(&:arena_agent_id)
      end
    end
  end
end
