# frozen_string_literal: true

module Arena
  # Maps a strategy_key + an agent's config to a configured strategy instance.
  module StrategyRegistry
    # +params+ is the schema of user-tunable numeric knobs: { key => { min:, max:, default: } }.
    # It is the single source of truth for both the creation form and config validation.
    # +universe_category+ (optional) narrows the tradeable universe to one Asset
    # category (e.g. goldbug → "commodity"); it is a fixed property of the strategy,
    # not user-tunable, and is stamped into the agent's config at creation.
    Entry = Struct.new(:key, :klass, :defaults, :label, :params, :universe_category, keyword_init: true)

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
        universe_category: "commodity",
        params: {
          top_n: { min: 1, max: 10, default: 5 },
          lookback: { min: 1, max: 60, default: 20 }
        }
      ),
      crypto_degen: Entry.new(
        key: :crypto_degen, klass: Arena::Strategies::CryptoDegen,
        defaults: { top_n: 5, lookback: 3 }, label: "Crypto Degen",
        universe_category: "crypto",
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
      )
    }.freeze

    def self.keys
      REGISTRY.keys.map(&:to_s)
    end

    def self.fetch(key)
      REGISTRY.fetch(key.to_sym)
    end

    def self.build(agent)
      entry = fetch(agent.strategy_key)
      entry.klass.new(config: entry.defaults.merge(agent.config.symbolize_keys))
    end

    def self.label_for(key)
      REGISTRY[key.to_sym]&.label || key.to_s.titleize
    end
  end
end
