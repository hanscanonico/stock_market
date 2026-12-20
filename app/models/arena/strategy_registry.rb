# frozen_string_literal: true

module Arena
  module StrategyRegistry
    # +params+ ({ key => { min:, max:, default: } }) drives the creation form, the permit list and clamping;
    # +fixed+ holds settings users cannot tune. House agents read defaults live, user agents keep their saved config.
    Entry = Struct.new(:key, :klass, :label, :params, :fixed, :universe_category, :house_only, :benchmark_symbol,
                       keyword_init: true) do
      def initialize(params: {}, fixed: {}, **)
        super
      end

      def defaults
        params.transform_values { |bounds| bounds[:default] }.merge(fixed)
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
        key: :oversold_rsi, klass: Arena::Strategies::OversoldRsi, label: "Mean Reverter",
        params: {
          top_n: TOP_N,
          rsi_period: { min: 2, max: 50, default: 14 },
          max_rsi: { min: 1, max: 99, default: 35 }
        }
      ),
      momentum_5d: Entry.new(
        key: :momentum_5d, klass: Arena::Strategies::Momentum5d, label: "Momentum Rider",
        params: { top_n: TOP_N, lookback: LOOKBACK.merge(default: 5) }
      ),
      random_monkey: Entry.new(
        key: :random_monkey, klass: Arena::Strategies::RandomMonkey, label: "Random Monkey",
        params: { top_n: TOP_N }, fixed: { seed_salt: "monkey" }
      ),
      bollinger_breakout: Entry.new(
        key: :bollinger_breakout, klass: Arena::Strategies::BollingerBreakout, label: "Breakout Hunter",
        params: { top_n: TOP_N, bb_period: { min: 5, max: 50, default: 20 } }
      ),
      dog_of_week: Entry.new(
        key: :dog_of_week, klass: Arena::Strategies::DogOfWeek, label: "Dog Catcher",
        params: { top_n: TOP_N, lookback: LOOKBACK.merge(default: 5) }
      ),
      goldbug: Entry.new(
        key: :goldbug, klass: Arena::Strategies::Momentum5d, label: "Gold Bug",
        universe_category: "commodity", benchmark_symbol: "GC=F",
        params: { top_n: TOP_N, lookback: LOOKBACK.merge(default: 20) }
      ),
      crypto_degen: Entry.new(
        key: :crypto_degen, klass: Arena::Strategies::Momentum5d, label: "Crypto Degen",
        universe_category: "crypto", benchmark_symbol: "BTC-USD",
        params: { top_n: TOP_N, lookback: LOOKBACK.merge(default: 3) }
      ),
      market_baseline: Entry.new(
        key: :market_baseline, klass: Arena::Strategies::MarketBaseline, label: "Mr. Market",
        params: { top_n: TOP_N.merge(default: 10) }
      ),
      all_weather: Entry.new(
        key: :all_weather, klass: Arena::Strategies::AllWeather, label: "All Weather",
        params: { top_n: TOP_N, lookback: { min: 5, max: 90, default: 30 } }
      ),
      claude_haiku: Entry.new(
        key: :claude_haiku, klass: Arena::Strategies::Claude, label: "Claude Haiku",
        fixed: { top_n: 5, model: "claude-haiku-5-5" }, house_only: true
      ),
      claude_sonnet: Entry.new(
        key: :claude_sonnet, klass: Arena::Strategies::Claude, label: "Claude Sonnet",
        fixed: { top_n: 5, model: "claude-sonnet-5-5" }, house_only: true
      ),
      claude_opus: Entry.new(
        key: :claude_opus, klass: Arena::Strategies::Claude, label: "Claude Opus",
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
      entry.klass.new(config: entry.defaults.merge(agent.config.symbolize_keys), agent: agent)
    end

    def self.label_for(key)
      REGISTRY[key.to_sym]&.label || key.to_s.titleize
    end
  end
end
