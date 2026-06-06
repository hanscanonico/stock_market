# frozen_string_literal: true

module Arena
  # Maps a strategy_key + an agent's config to a configured strategy instance.
  module StrategyRegistry
    # +params+ is the schema of user-tunable numeric knobs: { key => { min:, max:, default: } }.
    # It is the single source of truth for both the creation form and config validation.
    Entry = Struct.new(:key, :klass, :defaults, :label, :params, keyword_init: true)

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
