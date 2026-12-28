# frozen_string_literal: true

module Arena
  # No cohort grouping: private agents run continuously.
  class MyAgentsPage
    def self.build(user:)
      new(user: user)
    end

    def initialize(user:)
      @user = user
    end

    def agents
      @agents ||= @user.arena_agents.order(created_at: :desc)
    end

    def limit
      Entitlement.arena_agent_limit(@user)
    end

    def running = agents.count { !it.paused? }

    def agent_count
      I18n.t("arena.agents.index.#{limit ? 'used' : 'running'}", used: running, limit: limit)
    end

    def full?
      !Entitlement.arena_agent_quota_left?(@user)
    end

    def upgrade?
      full? && limit.present?
    end

    def rows
      @rows ||= begin
        standings = last_turns.merge(live.standings.slice(*last_turns.keys))
        rounds.map { |agent, round| row_for(agent, standings[round&.id]) }
      end
    end

    def starting_points = StartingPoint.all

    def live = @live ||= LiveStandings.new(rounds.values.compact)
    def valued_on = last_turns.each_value.map(&:on).max

    private

    def rounds
      @rounds ||= begin
        open = Round.where(arena_agent_id: agents.map(&:id), status: "open").index_by(&:arena_agent_id)
        agents.index_with { |agent| open[agent.id] }
      end
    end

    def last_turns = @last_turns ||= Standing.of(rounds.values.compact)

    def row_for(agent, standing)
      {
        agent: agent,
        email_switch: (email_switch(agent) if Entitlement.email_arena_trades?(@user)),
        label: Arena::StrategyRegistry.label_for(agent.strategy_key),
        current_value: standing&.value,
        current_return: standing&.return_pct,
        waits_for: (I18n.t("arena.agents.index.not_started.#{agent.waits_for}") unless standing)
      }
    end

    def email_switch(agent)
      { action: agent.email_trades? ? "turn_off" : "turn_on", email_trades: !agent.email_trades? }
    end
  end
end
