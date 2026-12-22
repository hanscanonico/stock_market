# frozen_string_literal: true

module Arena
  # Keeps the full universe scan off the request path. Without market data yet, Arena::DailyJob
  # opens the round instead.
  class OpenAgentRoundJob < ApplicationJob
    queue_as :critical

    def perform(agent)
      return if agent.current_round

      on = UniverseService.candidates(agent).newest_price_date # its own: a stock has no close on a crypto weekend
      return if on.nil?

      Arena::RoundOpeningService.call(agent: agent, on: on)
    end
  end
end
