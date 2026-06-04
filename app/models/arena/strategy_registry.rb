# frozen_string_literal: true

module Arena
  # Maps a strategy_key + an agent's config to a configured strategy instance.
  module StrategyRegistry
    Entry = Struct.new(:key, :klass, :defaults, :label, keyword_init: true)

    REGISTRY = {
      oversold_rsi: Entry.new(
        key: :oversold_rsi, klass: Arena::Strategies::OversoldRsi,
        defaults: { top_n: 5, rsi_period: 14, max_rsi: 35 }, label: "Mean Reverter"
      ),
      momentum_5d: Entry.new(
        key: :momentum_5d, klass: Arena::Strategies::Momentum5d,
        defaults: { top_n: 5, lookback: 5 }, label: "Momentum Rider"
      ),
      random_monkey: Entry.new(
        key: :random_monkey, klass: Arena::Strategies::RandomMonkey,
        defaults: { top_n: 5, seed_salt: "monkey" }, label: "Random Monkey"
      )
    }.freeze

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
