# frozen_string_literal: true

module Arena
  # Read-side view model for the new-agent form. Exposes the strategy options,
  # one rendered input group per strategy (the Stimulus controller toggles them
  # by the data-strategy attribute), the competitive horizon options, and any
  # prior values/errors carried over from a failed submission. No writes.
  class AgentForm
    def self.build(agent: nil, params: {})
      new(agent: agent, params: params)
    end

    def initialize(agent:, params:)
      @agent = agent || Arena::Agent.new
      @params = params
    end

    attr_reader :agent

    def strategy_options
      Arena::StrategyRegistry::REGISTRY.map { |key, entry| [entry.label, key.to_s] }
    end

    def horizon_options
      Arena::Agent::HORIZONS.map { |h| [I18n.t("arena.horizons.#{h}"), h] }
    end

    def selected_strategy_key
      @params[:strategy_key].presence || agent.strategy_key.presence || default_strategy_key
    end

    def default_strategy_key
      Arena::StrategyRegistry.keys.first
    end

    # Tunable params for one strategy, with the value to prefill (submitted or default).
    def params_for(strategy_key)
      entry = Arena::StrategyRegistry.fetch(strategy_key)
      submitted = @params[:config] || {}
      entry.params.map do |key, bounds|
        value = submitted[key.to_s].presence || bounds[:default]
        { key: key.to_s, value: value, min: bounds[:min], max: bounds[:max] }
      end
    end

    # [[strategy_key, label, [param,...]], ...] for rendering one input group per strategy.
    def strategies_with_params
      Arena::StrategyRegistry::REGISTRY.map do |key, entry|
        [key.to_s, entry.label, params_for(key.to_s)]
      end
    end

    def public_selected?
      ActiveModel::Type::Boolean.new.cast(@params[:public])
    end

    def frictionless_selected?
      ActiveModel::Type::Boolean.new.cast(@params[:frictionless]) ||
        agent.config["frictionless"]
    end
  end
end
