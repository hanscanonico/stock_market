# frozen_string_literal: true

module Arena
  # Creates (idempotently) the house roster — every registered strategy across
  # every competitive horizon. Rounds are opened by Arena::DailyJob.
  class BootstrapService
    include Callable

    def call
      Arena::Agent::HORIZONS.flat_map do |horizon|
        Arena::StrategyRegistry.keys.map { |strategy_key| ensure_agent(strategy_key, horizon) }
      end
    end

    private

    def ensure_agent(strategy_key, horizon)
      entry = Arena::StrategyRegistry.fetch(strategy_key)
      slug = "#{strategy_key.to_s.dasherize}-#{horizon.dasherize}"
      Arena::Agent.find_or_create_by!(slug: slug) do |agent|
        agent.name = "#{entry.label} (#{horizon.titleize})"
        agent.strategy_key = strategy_key.to_s
        agent.horizon = horizon
        agent.config = entry.universe_category ? { "universe_category" => entry.universe_category } : {}
        agent.active = true
        agent.public = true
      end
    end
  end
end
