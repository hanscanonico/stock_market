# frozen_string_literal: true

module Arena
  # Creates (idempotently) the house roster — every Phase-1 strategy across all
  # four horizons. Rounds are opened by Arena::DailyJob.
  class BootstrapService
    include Callable

    STRATEGY_KEYS = %i[oversold_rsi momentum_5d random_monkey].freeze

    def call
      Arena::Agent::HORIZONS.flat_map do |horizon|
        STRATEGY_KEYS.map { |strategy_key| ensure_agent(strategy_key, horizon) }
      end
    end

    private

    def ensure_agent(strategy_key, horizon)
      slug = "#{strategy_key.to_s.dasherize}-#{horizon}"
      Arena::Agent.find_or_create_by!(slug: slug) do |agent|
        agent.name = "#{Arena::StrategyRegistry.label_for(strategy_key)} (#{horizon.titleize})"
        agent.strategy_key = strategy_key.to_s
        agent.horizon = horizon
        agent.config = {}
        agent.active = true
        agent.public = true
      end
    end
  end
end
