# frozen_string_literal: true

module Arena
  # Opens (and allocates) an agent's first round off the request path. Used to
  # start private agents immediately on creation without blocking the web
  # request on a full universe scan. Idempotent: skips if the agent already has
  # an open round or if there is no market data yet (the daily job is the
  # fallback in that case).
  class OpenAgentRoundJob < ApplicationJob
    queue_as :critical

    def perform(agent)
      return if agent.current_round

      on = Assets::Value.maximum(:date)
      return if on.nil?

      Arena::RoundOpeningService.call(agent: agent, on: on)
    end
  end
end
