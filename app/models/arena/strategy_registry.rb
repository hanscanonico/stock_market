# frozen_string_literal: true

module Arena
  module StrategyRegistry
    # +params+ ({ key => { min:, max:, default: } }) drives the creation form, the permit list and clamping;
    # +fixed+ holds settings users cannot tune. House agents read defaults live, user agents keep their saved config.
    Entry = Struct.new(:klass, :label, :params, :fixed, :universe_category, :house_only, :benchmark_symbol,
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
        universe_category: "commodity", benchmark_symbol: "GC=F",
        params: { top_n: TOP_N, lookback: LOOKBACK.merge(default: 20) }
      ),
      crypto_degen: Entry.new(
        klass: Arena::Strategies::Momentum5d, label: "Crypto Degen",
        universe_category: "crypto", benchmark_symbol: "BTC-USD",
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
        fixed: { top_n: 5, model: "claude-sonnet-5-5" }, house_only: true
      ),
      claude_opus: Entry.new(
        klass: Arena::Strategies::Claude, label: "Claude Opus",
        fixed: { top_n: 5, model: "claude-opus-5-5" }, house_only: true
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

    def self.replayable?(key)
      user_selectable.key?(key.to_s.to_sym)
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

    def self.param_keys
      REGISTRY.values.flat_map { |entry| entry.params.keys }.uniq
    end

    def self.claude_keys
      REGISTRY.select { |_key, entry| entry.klass <= Arena::Strategies::Claude }.keys.map(&:to_s)
    end

    def self.fetch(key)
      REGISTRY.fetch(key.to_sym)
    end

    def self.config_for(key, submitted, frictionless: false)
      return {} unless key?(key)

      fetch(key).clamp(submitted).merge("frictionless" => ActiveModel::Type::Boolean.new.cast(frictionless) || false)
    end

    def self.build(agent)
      entry = fetch(agent.strategy_key)
      entry.klass.new(config: entry.effective(agent.config), agent: agent)
    end

    def self.description_for(key)
      I18n.t("arena.strategies.#{key}")
    end

    def self.label_for(key)
      REGISTRY[key.to_sym]&.label || key.to_s.titleize
    end
  end
end
