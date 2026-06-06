# frozen_string_literal: true

module Arena
  # Read-side view model for a user's own agents ("My Agents"). Lists each agent
  # with its strategy label, visibility, and current round's live value/return.
  # No competitive cohort grouping — private agents run continuously. No writes.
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

    def rows
      @rows ||= agents.map { |agent| row_for(agent) }
    end

    private

    def row_for(agent)
      round = agent.current_round
      value = portfolio_value(round)
      {
        agent: agent,
        label: Arena::StrategyRegistry.label_for(agent.strategy_key),
        current_value: value,
        current_return: return_pct(round, value)
      }
    end

    def portfolio_value(round)
      return nil if round.nil? || latest_date.nil?

      Arena::ValuationService.call(round: round, on: latest_date)
    end

    def return_pct(round, value)
      return nil if value.nil? || round.starting_cash.to_d.zero?

      ((value - round.starting_cash) / round.starting_cash * 100).to_f.round(2)
    end

    def latest_date
      return @latest_date if defined?(@latest_date)

      @latest_date = Assets::Value.maximum(:date)
    end
  end
end
