# frozen_string_literal: true

module Arena
  module StrategyRegistry
    # +params+ ({ key => { min:, max:, default: } }) drives the form, the permit list and clamping; +fixed+ settings
    # can't be tuned. House agents read defaults live, users' keep their config. +recipe+ is what users write.
    Entry = Struct.new(:klass, :label, :params, :fixed, :universe_category, :house_only, :recipe, :takes_picks,
                       keyword_init: true) do
      def initialize(params: {}, fixed: {}, **)
        super
      end

      def defaults
        params.transform_values { |bounds| bounds[:default] }.merge(fixed)
      end

      def effective(config)
        defaults.merge(config.symbolize_keys)
      end

      def clamp(submitted)
        params.to_h do |param, bounds|
          raw = submitted[param.to_s] || submitted[param]
          [param.to_s, (raw.presence || bounds[:default]).to_i.clamp(bounds[:min], bounds[:max])]
        end
      end
    end

    TOP_N = { min: 1, max: 10, default: 5 }.freeze
    LOOKBACK = { min: 1, max: 60 }.freeze

    REGISTRY = {
      custom_rules: Entry.new(klass: Arena::Strategies::CustomRules, params: { top_n: TOP_N }, recipe: Rulebook),
      fixed_mix: Entry.new(klass: Arena::Strategies::FixedMix, recipe: Mix),
      rotation: Entry.new(klass: Arena::Strategies::Rotation, recipe: Rotation,
                          params: { top_n: TOP_N.merge(default: 3), months: { min: 1, max: 12, default: 6 } }),
      assistant_picks: Entry.new(klass: Arena::Strategies::AssistantPicks, params: { top_n: TOP_N }, takes_picks: true),
      oversold_rsi: Entry.new(
        klass: Arena::Strategies::OversoldRsi, label: "Mean Reverter",
        params: {
          top_n: TOP_N,
          rsi_period: { min: 2, max: 50, default: 14 },
          max_rsi: { min: 1, max: 99, default: 35 }
        }
      ),
      momentum_5d: Entry.new(
        klass: Arena::Strategies::Momentum5d, label: "Momentum Rider",
        params: { top_n: TOP_N, lookback: LOOKBACK.merge(default: 5) }
      ),
      random_monkey: Entry.new(
        klass: Arena::Strategies::RandomMonkey, label: "Random Monkey",
        params: { top_n: TOP_N }, fixed: { seed_salt: "monkey" }
      ),
      bollinger_breakout: Entry.new(
        klass: Arena::Strategies::BollingerBreakout, label: "Breakout Hunter",
        params: { top_n: TOP_N, bb_period: { min: 5, max: 50, default: 20 } }
      ),
      dog_of_week: Entry.new(
        klass: Arena::Strategies::DogOfWeek, label: "Dog Catcher",
        params: { top_n: TOP_N, lookback: LOOKBACK.merge(default: 5) }
      ),
      goldbug: Entry.new(
        klass: Arena::Strategies::Momentum5d, label: "Gold Bug",
        universe_category: "commodity",
        params: { top_n: TOP_N, lookback: LOOKBACK.merge(default: 20) }
      ),
      crypto_degen: Entry.new(
        klass: Arena::Strategies::Momentum5d, label: "Crypto Degen",
        universe_category: "crypto",
        params: { top_n: TOP_N, lookback: LOOKBACK.merge(default: 3) }
      ),
      market_baseline: Entry.new(
        klass: Arena::Strategies::MarketBaseline, label: "Mr. Market",
        params: { top_n: TOP_N.merge(default: 10) }
      ),
      all_weather: Entry.new(
        klass: Arena::Strategies::AllWeather, label: "All Weather",
        params: { top_n: TOP_N, lookback: { min: 5, max: 90, default: 30 } }
      ),
      claude_haiku: Entry.new(
        klass: Arena::Strategies::Claude, label: "Claude Haiku",
        fixed: { top_n: 5, model: "claude-haiku-5-5" }, house_only: true
      ),
      claude_sonnet: Entry.new(
        klass: Arena::Strategies::Claude, label: "Claude Sonnet",
        fixed: { top_n: 5, model: "claude-sonnet-5-6" }, house_only: true
      ),
      claude_opus: Entry.new(
        klass: Arena::Strategies::Claude, label: "Claude Opus",
        fixed: { top_n: 5, model: "claude-opus-5-6" }, house_only: true
      )
    }.freeze

    def self.keys
      REGISTRY.keys.map(&:to_s)
    end

    def self.key?(key)
      REGISTRY.key?(key.to_s.to_sym)
    end

    # house_only entries spend the owner's API budget.
    def self.user_selectable
      REGISTRY.reject { |_key, entry| entry.house_only }
    end

    # Nobody can say what an assistant would have picked in the past.
    def self.replayable
      user_selectable.reject { |_key, entry| entry.takes_picks }
    end

    def self.replayable?(key) = replayable.key?(key.to_s.to_sym)
    # A class that includes Recipe, nil for the strategies that users don't write.
    def self.recipe_of(key) = REGISTRY[key.to_s.to_sym]&.recipe
    def self.ruled?(key) = recipe_of(key) == Rulebook
    def self.mixed?(key) = recipe_of(key) == Mix
    def self.takes_picks?(key) = REGISTRY[key.to_s.to_sym]&.takes_picks || false

    # The strategies the house runs itself, on every horizon.
    def self.house_keys
      REGISTRY.reject { |_key, entry| entry.recipe || entry.takes_picks }.keys.map(&:to_s)
    end

    # universe_category is still stamped on agents and backtests saved before STO-24.
    def self.tunable_settings(config)
      config.except("frictionless", "universe_category")
    end

    # What users tuned, as the strategy will read it.
    def self.settings_for(key, config)
      entry = fetch(key)
      entry.effective(config).slice(*entry.params.keys).stringify_keys
    end

    # What a strategy form may submit under config.
    def self.permitted_config
      entries = REGISTRY.values
      entries.flat_map { |entry| entry.params.keys }.uniq + entries.filter_map(&:recipe).uniq.flat_map { it::FIELDS }
    end

    # A Rulebook, a Mix or a Rotation as +config+ has it, nil for the other strategies.
    def self.recipe_in(config, key:)
      recipe_of(key)&.build(config)
    end

    def self.claude_models = claude_keys.map { |key| fetch(key).fixed.fetch(:model) }

    def self.claude_keys
      REGISTRY.select { |_key, entry| entry.klass <= Arena::Strategies::Claude }.keys.map(&:to_s)
    end

    def self.fetch(key)
      REGISTRY.fetch(key.to_sym)
    end

    def self.config_for(key, submitted, frictionless: false)
      return {} unless key?(key)

      written = recipe_in(submitted, key: key)&.to_config
      fit_holdings(fetch(key).clamp(submitted).merge(written.to_h))
        .merge("frictionless" => ActiveModel::Type::Boolean.new.cast(frictionless) || false)
    end

    # No more places than assets to fill them, or part of the cash could never be invested.
    def self.fit_holdings(config)
      return config if config["symbols"].blank?

      config.merge("top_n" => [config["top_n"], config["symbols"].size].min)
    end
    private_class_method :fit_holdings

    def self.build(agent)
      entry = fetch(agent.strategy_key)
      entry.klass.new(config: entry.effective(agent.config), agent: agent)
    end

    def self.description_for(key)
      I18n.t("arena.strategies.#{key}")
    end

    # The other strategies have proper names, the same in every language.
    def self.label_for(key)
      entry = REGISTRY[key.to_sym]
      return I18n.t("arena.#{entry.recipe.model_name.element}.name") if entry&.recipe
      return I18n.t("arena.picks.name") if entry&.takes_picks

      entry&.label || key.to_s.titleize
    end
  end
end
