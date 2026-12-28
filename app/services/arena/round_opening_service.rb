# frozen_string_literal: true

module Arena
  class RoundOpeningService
    include Callable

    def initialize(agent:, on:)
      @agent = agent
      @on = on
    end

    # Nil for an agent that is paused, or still waits for its picks.
    def call
      return unless @agent.ready_on?(@on)

      # Atomic: if the initial allocation fails, roll back the round too rather
      # than leaving an empty open round that won't fill until the next turn.
      @agent.rounds.transaction do
        round = @agent.rounds.create!(Arena::Round.opening_attributes(horizon: @agent.horizon, on: @on))
        Arena::RebalanceService.call(round: round, on: @on)
        round
      end
    end
  end
end
