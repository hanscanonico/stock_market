# frozen_string_literal: true

module Arena
  # Maps a strategy_key + an agent's config to a configured strategy instance.
  module StrategyRegistry
    # +params+ ({ key => { min:, max:, default: } }) drives both the creation form and config validation.
    # +universe_category+ is fixed per strategy, not user-tunable, and stamped into the config at creation.
    Entry = Struct.new(:key, :klass, :defaults, :label, :params, :universe_category, :house_only, :benchmark_symbol,
                       keyword_init: true)

    REGISTRY = {
      oversold_rsi: Entry.new(
        key: :oversold_rsi, klass: Arena::Strategies::OversoldRsi,
        defaults: { top_n: 5, rsi_period: 14, max_rsi: 35 }, label: "Mean Reverter",
        params: {
          top_n: { min: 1, max: 10, default: 5 },
          rsi_period: { min: 2, max: 50, default: 14 },
          max_rsi: { min: 1, max: 99, default: 35 }
        }
      ),
      momentum_5d: Entry.new(
        key: :momentum_5d, klass: Arena::Strategies::Momentum5d,
        defaults: { top_n: 5, lookback: 5 }, label: "Momentum Rider",
        params: {
          top_n: { min: 1, max: 10, default: 5 },
          lookback: { min: 1, max: 60, default: 5 }
        }
      ),
      random_monkey: Entry.new(
        key: :random_monkey, klass: Arena::Strategies::RandomMonkey,
        defaults: { top_n: 5, seed_salt: "monkey" }, label: "Random Monkey",
        params: {
          top_n: { min: 1, max: 10, default: 5 }
        }
      ),
      bollinger_breakout: Entry.new(
        key: :bollinger_breakout, klass: Arena::Strategies::BollingerBreakout,
        defaults: { top_n: 5, bb_period: 20 }, label: "Breakout Hunter",
        params: {
          top_n: { min: 1, max: 10, default: 5 },
          bb_period: { min: 5, max: 50, default: 20 }
        }
      ),
      dog_of_week: Entry.new(
        key: :dog_of_week, klass: Arena::Strategies::DogOfWeek,
        defaults: { top_n: 5, lookback: 5 }, label: "Dog Catcher",
        params: {
          top_n: { min: 1, max: 10, default: 5 },
          lookback: { min: 1, max: 60, default: 5 }
        }
      ),
      goldbug: Entry.new(
        key: :goldbug, klass: Arena::Strategies::Goldbug,
        defaults: { top_n: 5, lookback: 20 }, label: "Gold Bug",
        universe_category: "commodity", benchmark_symbol: "GC=F",
        params: {
          top_n: { min: 1, max: 10, default: 5 },
          lookback: { min: 1, max: 60, default: 20 }
        }
      ),
      crypto_degen: Entry.new(
        key: :crypto_degen, klass: Arena::Strategies::CryptoDegen,
        defaults: { top_n: 5, lookback: 3 }, label: "Crypto Degen",
        universe_category: "crypto", benchmark_symbol: "BTC-USD",
        params: {
          top_n: { min: 1, max: 10, default: 5 },
          lookback: { min: 1, max: 60, default: 3 }
        }
      ),
      market_baseline: Entry.new(
        key: :market_baseline, klass: Arena::Strategies::MarketBaseline,
        defaults: { top_n: 10 }, label: "Mr. Market",
        params: {
          top_n: { min: 1, max: 10, default: 10 }
        }
      ),
      all_weather: Entry.new(
        key: :all_weather, klass: Arena::Strategies::AllWeather,
        defaults: { top_n: 5, lookback: 30 }, label: "All Weather",
        params: {
          top_n: { min: 1, max: 10, default: 5 },
          lookback: { min: 5, max: 90, default: 30 }
        }
      ),
      claude_haiku: Entry.new(
        key: :claude_haiku, klass: Arena::Strategies::ClaudeHaiku,
        defaults: { top_n: 5, model: "claude-haiku-5-5" }, label: "Claude Haiku",
        params: {}, house_only: true
      ),
      claude_sonnet: Entry.new(
        key: :claude_sonnet, klass: Arena::Strategies::ClaudeSonnet,
        defaults: { top_n: 5, model: "claude-sonnet-5-5" }, label: "Claude Sonnet",
        params: {}, house_only: true
      ),
      claude_opus: Entry.new(
        key: :claude_opus, klass: Arena::Strategies::ClaudeOpus,
        defaults: { top_n: 5, model: "claude-opus-5-5" }, label: "Claude Opus",
        params: {}, house_only: true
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

    # A config without what is stamped rather than chosen.
    def self.tunable_settings(config)
      config.except("frictionless", "universe_category")
    end

    def self.claude_keys
      REGISTRY.select { |_key, entry| entry.klass <= Arena::Strategies::Claude }.keys.map(&:to_s)
    end

    def self.fetch(key)
      REGISTRY.fetch(key.to_sym)
    end

    # Submitted params clamped to the entry's bounds. universe_category is stamped, not user-tunable, so
    # UniverseService narrows the universe for niche strategies (e.g. goldbug).
    def self.config_for(key, submitted, frictionless: false)
      return {} unless keys.include?(key.to_s)

      entry = fetch(key)
      config = entry.params.to_h do |param, bounds|
        raw = submitted[param.to_s] || submitted[param]
        [param.to_s, (raw.presence || bounds[:default]).to_i.clamp(bounds[:min], bounds[:max])]
      end
      config["frictionless"] = ActiveModel::Type::Boolean.new.cast(frictionless) || false
      config["universe_category"] = entry.universe_category if entry.universe_category
      config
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
