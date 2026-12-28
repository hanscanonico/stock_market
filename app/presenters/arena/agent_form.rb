# frozen_string_literal: true

module Arena
  # One input group per strategy; the Stimulus controller toggles them by data-strategy.
  class AgentForm
    RECIPE_FIELDS = { Rulebook => "arena/rules/fields", Mix => "arena/mixes/fields" }.freeze
    MIX_ROWS_SHOWN = 4

    def self.build(agent: nil, params: {}, can_publish: false, strategies: StrategyRegistry.user_selectable)
      new(agent: agent, params: params, can_publish: can_publish, strategies: strategies)
    end

    def initialize(agent:, params:, can_publish:, strategies:)
      @agent = agent || Arena::Agent.new
      @params = params
      @can_publish = can_publish
      @strategies = strategies
    end

    attr_reader :agent

    def strategy_options
      @strategies.keys.map { |key| [Arena::StrategyRegistry.label_for(key), key.to_s] }
    end

    def template
      return @template if defined?(@template)

      from_scratch = @params[:strategy_key].blank? && agent.strategy_key.blank?
      @template = RuleTemplate.find(@params[:template].to_s) || (RuleTemplate.default if from_scratch)
    end

    # As many rows as a rulebook may have on each side, the unused ones empty.
    def rule_rows(side)
      slots = side == :buy ? Rulebook::BUY_SLOTS : Rulebook::SELL_SLOTS
      Array.new(slots) { |index| rulebook.public_send(side)[index]&.displayed || Rule.new }
    end

    def rulebook
      @rulebook ||= Rulebook.build(rules_config)
    end

    def mix
      @mix ||= Mix.build(mix_config)
    end

    # As many rows as a mix may have, the unused ones empty: those to show at once, and the others.
    def mix_rows
      rows = Array.new(Mix::MAX_SYMBOLS) { |index| mix.parts[index] || Mix::Part.new(symbol: nil, percent: nil) }
      shown = [mix.parts.size, MIX_ROWS_SHOWN].max
      [rows.first(shown), rows.drop(shown)]
    end

    def mix_assets
      @mix_assets ||= UniverseService.assets.where(symbol: mix.symbols).index_by(&:symbol)
    end

    def chosen_assets
      @chosen_assets ||= UniverseService.assets.where(symbol: rulebook.symbols).in_name_order
    end

    def horizon_options
      Arena::Agent::HORIZONS.map { |h| [I18n.t("arena.horizons.#{h}"), h] }
    end

    def selected_horizon
      Arena::Agent::HORIZONS.include?(@params[:horizon]) ? @params[:horizon] : agent.horizon
    end

    def selected_strategy_key
      return "custom_rules" if template

      @params[:strategy_key].presence || agent.strategy_key
    end

    def params_for(strategy_key)
      entry = Arena::StrategyRegistry.fetch(strategy_key)
      config = config_for(strategy_key)
      entry.params.map do |key, bounds|
        value = config[key.to_s].presence || bounds[:default]
        { key: key.to_s, value: value, min: bounds[:min], max: bounds[:max] }
      end
    end

    def selected_config = config_for(selected_strategy_key)

    def strategy_groups
      @strategies.map do |key, entry|
        { key: key.to_s, params: params_for(key.to_s), recipe_fields: RECIPE_FIELDS[entry.recipe],
          takes_picks: entry.takes_picks }
      end
    end

    def public_selected?
      @can_publish && ActiveModel::Type::Boolean.new.cast(@params[:public])
    end

    def frictionless_selected?
      ActiveModel::Type::Boolean.new.cast(@params[:frictionless]) ||
        agent.config["frictionless"]
    end

    private

    def config_for(strategy_key)
      return rules_config if StrategyRegistry.ruled?(strategy_key)

      StrategyRegistry.mixed?(strategy_key) ? mix_config : submitted_config
    end

    def submitted_config
      @submitted_config ||= @params[:config].to_h.with_indifferent_access
    end

    # An example rather than empty rows, until the user has submitted rules of their own. Chosen assets and limits stay.
    def rules_config
      return submitted_config if template.nil? && submitted_config.key?(:buy)

      (template || RuleTemplate.default).config.merge(submitted_config.slice(:symbols, *Rulebook::LIMITS.keys))
    end

    # An example too, until the user has submitted a mix.
    def mix_config = submitted_config.key?(:mix) ? submitted_config : Mix::EXAMPLE
  end
end
