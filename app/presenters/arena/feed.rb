# frozen_string_literal: true

module Arena
  # What a feed reader is told of the Arena: each day's decisions of the Claude agents, and the rounds that finished.
  class Feed
    DAYS = 20
    ROUNDS_PER_HORIZON = 5
    RECENT = ->(scope, **) { [nil, scope.status_succeeded.limit(DAYS).to_a] }

    # +decisions+ holds [agent page, decision] pairs, one per model.
    Day = Data.define(:date, :decisions) do
      def updated_at = decisions.map { |_, decision| decision.created_at }.max
    end

    def self.build = new

    # Newest first; on the same day, the results come before the decisions.
    def entries
      @entries ||= (rounds.map { |round| [round.closed_on, 1, round] } + days.map { |day| [day.date, 0, day] })
                   .sort_by { |date, order, _| [date, order] }.reverse.map(&:last)
    end

    def updated_at
      entries.map(&:updated_at).max
    end

    private

    def days
      decided = agent_pages.flat_map { |page| page.decisions.map { |decision| [page, decision] } }
      decided.group_by { |_, decision| decision.as_of }
             .map { |date, decisions| Day.new(date: date, decisions: decisions) }
             .max_by(DAYS, &:date)
    end

    def agent_pages
      keys = StrategyRegistry.claude_keys
      Agent.active.listed.where(user_id: nil, strategy_key: keys, horizon: LeaderboardPage::DEFAULT_HORIZON)
           .sort_by { |agent| keys.index(agent.strategy_key) }
           .map { |agent| AgentPage.new(agent: agent, paginate: RECENT) }
    end

    # The standings of a provisional round can still change.
    def rounds
      Agent::HORIZONS.flat_map { |horizon| FinishedRound.recent(horizon, limit: ROUNDS_PER_HORIZON) }
                     .reject(&:provisional?)
    end
  end
end
