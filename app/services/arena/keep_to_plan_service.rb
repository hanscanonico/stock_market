# frozen_string_literal: true

module Arena
  # Runs as many of a member's agents as their plan allows, and pauses the others.
  class KeepToPlanService
    include Callable

    def initialize(user, chosen: nil)
      @user = user
      @chosen = chosen
    end

    # Returns what it has just paused.
    def call
      @user.with_lock do
        kept = by_priority.first(Entitlement.arena_agent_limit(@user) || agents.size)
        (agents.select(&:paused?) & kept).each(&:resume)
        (agents.reject(&:paused?) - kept).each(&:pause)
      end
    end

    private

    def agents = @agents ||= @user.arena_agents.order(:created_at, :id).to_a

    # The chosen one, then those that trade, then the oldest that is paused.
    def by_priority
      agents.sort_by.with_index { |agent, age| [agent == @chosen ? 0 : 1, agent.paused? ? 1 : 0, age] }
    end
  end
end
