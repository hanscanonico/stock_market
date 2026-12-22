# frozen_string_literal: true

module Arena
  # The Claude agents' record against the S&P 500, beside the agent that picks at random in the same rounds.
  class ClaudePage
    BASELINE = "random_monkey"
    HORIZON = LeaderboardPage::DEFAULT_HORIZON
    NEWEST = ->(scope, **) { [nil, scope.limit(1).to_a] }
    FAVOURITES = 10

    # +agents+ are the ones still playing; the rounds of a retired one stay in the record.
    Tally = Data.define(:strategy_key, :agents, :rounds) do
      def name = StrategyRegistry.label_for(strategy_key)
      def finished = rounds.size
      def beaten = rounds.count { |round| round.edge_pct.positive? }
      def average_edge = (rounds.sum(&:edge_pct) / finished if rounds.any?)
    end

    def self.build = new

    def tallies
      @tallies ||= [*StrategyRegistry.claude_keys, BASELINE].map { |key| tally(key) }
                                                            .select { |tally| tally.rounds.any? }
    end

    def claude
      @claude ||= Tally.new(strategy_key: nil, agents: claude_agents, rounds: claude_rounds)
    end

    def baseline
      tallies.find { |tally| tally.strategy_key == BASELINE }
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

    def purchases
      @purchases ||= purchases_in(rounds_with(StrategyRegistry.claude_keys))
    end

    # The rounds whose purchases the page counts.
    def round_ids = rounds_with(StrategyRegistry.claude_keys).map(&:first)

    # Like the record above, held to the rounds that a Claude agent played too.
    def random_purchases
      @random_purchases ||= begin
        played = rounds_with(StrategyRegistry.claude_keys).to_set { |_, *window| window }
        purchases_in(rounds_with([BASELINE]).select { |_, *window| played.include?(window) })
      end
    end

    # The assets bought most often as [asset, row] pairs, with every one that ties for the last place.
    def favourites
      @favourites ||= begin
        rows = purchases.rows.reject { |row| row.bought < purchases.rows.first(FAVOURITES).last.bought }
        assets = Asset.where(id: rows.map(&:asset_id)).index_by(&:id)
        rows.map { |row| [assets.fetch(row.asset_id), row] }
      end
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

    def tally(key)
      Tally.new(strategy_key: key, agents: agents.select { |agent| agent.active? && agent.strategy_key == key },
                rounds: rounds_of(key))
    end

    def purchases_in(rounds)
      PurchaseRecord.new(PurchaseOutcomesService.call(round_ids: rounds.map(&:first)))
    end

    # [id, horizon, ends_on] of every round, whole or not.
    def rounds_with(keys)
      ids = agents.select { |agent| keys.include?(agent.strategy_key) }.map(&:id)
      Round.where(arena_agent_id: ids).pluck(:id, :horizon, :ends_on)
    end

    def agents
      @agents ||= Agent.listed.where(user_id: nil, strategy_key: [*StrategyRegistry.claude_keys, BASELINE])
                       .sort_by { |agent| Agent::HORIZONS.index(agent.horizon) || Agent::HORIZONS.size }
    end

    def claude_agents
      @claude_agents ||= StrategyRegistry.claude_keys.flat_map { |key| tally(key).agents }
    end

    def claude_rounds
      @claude_rounds ||= StrategyRegistry.claude_keys.flat_map { |key| whole_rounds.fetch(key, []) }
    end

    # The random agent is held to the rounds that a Claude agent played too.
    def rounds_of(key)
      rounds = whole_rounds.fetch(key, [])
      return rounds unless key == BASELINE

      played = claude_rounds.to_set { |round| [round.horizon, round.ends_on] }
      rounds.select { |round| played.include?([round.horizon, round.ends_on]) }
    end

    # { strategy key => its settled rounds }, without those an agent joined after their first day.
    def whole_rounds
      @whole_rounds ||= begin
        keys = agents.to_h { |agent| [agent.id, agent.strategy_key] }
        Round.status_settled.where(arena_agent_id: keys.keys)
             .where.not(return_pct: nil).where.not(benchmark_return_pct: nil)
             .select { |round| round.started_on == Calendar.window_for(round.horizon, round.ends_on)[:started_on] }
             .group_by { |round| keys.fetch(round.arena_agent_id) }
      end
    end
  end
end
