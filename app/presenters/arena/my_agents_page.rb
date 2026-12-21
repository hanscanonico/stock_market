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
      @rows ||= agents.map { |agent| row_for(agent) }
    end

    private

    def row_for(agent)
      round = agent.current_round
      value = portfolio_value(round)
      {
        agent: agent,
        email_switch: (email_switch(agent) if Entitlement.email_arena_trades?(@user)),
        label: Arena::StrategyRegistry.label_for(agent.strategy_key),
        current_value: value,
        current_return: round&.return_pct_at(value)
      }
    end

    def email_switch(agent)
      { action: agent.email_trades? ? "turn_off" : "turn_on", email_trades: !agent.email_trades? }
    end

    def portfolio_value(round)
      return nil if round.nil? || latest_date.nil?

      Arena::ValuationService.call(round: round, on: latest_date)
    end

    def latest_date
      return @latest_date if defined?(@latest_date)

      @latest_date = Asset.newest_price_date
    end
  end
end
