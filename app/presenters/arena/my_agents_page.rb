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

    def pro_limit = Entitlement::PRO_ARENA_AGENTS

    def full?
      !Entitlement.within_limit?(limit, agents.size)
    end

    def upgrade?
      full? && @user.free?
    end

    def rows
      @rows ||= begin
        rounds = agents.index_with(&:current_round)
        standings = Standing.of(rounds.values.compact)
        rounds.map { |agent, round| row_for(agent, standings[round&.id]) }
      end
    end

    private

    def row_for(agent, standing)
      {
        agent: agent,
        email_switch: (email_switch(agent) if Entitlement.email_arena_trades?(@user)),
        label: Arena::StrategyRegistry.label_for(agent.strategy_key),
        current_value: standing&.value,
        current_return: standing&.return_pct
      }
    end

    def email_switch(agent)
      { action: agent.email_trades? ? "turn_off" : "turn_on", email_trades: !agent.email_trades? }
    end
  end
end
