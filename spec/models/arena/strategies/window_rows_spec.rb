# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena strategy window rows" do
  def strategy_for(key, overrides = {})
    entry = Arena::StrategyRegistry.fetch(key)
    entry.klass.new(config: entry.defaults.merge(overrides))
  end

  def random_walk(rng)
    price = 100.0
    Array.new(Arena::RecentWindowService::DEFAULT_ROWS) do |i|
      price *= 1 + rng.rand(-0.04..0.04)
      Assets::Value.new(date: Date.new(2025, 1, 1) + i, close: price.round(4), volume: rng.rand(1_000..1_000_000))
    end
  end

  let(:full_window) do
    rng = Random.new(27)
    Array.new(12) { |i| build_stubbed(:asset, symbol: "W#{i}") }.index_with { random_walk(rng) }
  end

  default_rows = {
    oversold_rsi: 250, momentum_5d: 6, random_monkey: 1, bollinger_breakout: 21, dog_of_week: 6,
    goldbug: 21, crypto_degen: 4, market_baseline: 1, all_weather: 31,
    claude_haiku: 0, claude_sonnet: 0, claude_opus: 0, assistant_picks: 0, custom_rules: 21, fixed_mix: 2,
    rotation: 187
  }

  default_rows.each do |key, rows|
    it "#{key} needs #{rows} rows with its default config" do
      expect(strategy_for(key).window_rows).to eq(rows)
    end
  end

  it "covers every registered strategy" do
    expect(default_rows.keys).to match_array(Arena::StrategyRegistry::REGISTRY.keys)
  end

  # A rulebook reads its signals from the market, not from a window, and the two others don't rank.
  Arena::StrategyRegistry.replayable.except(:custom_rules, :fixed_mix, :rotation).each do |key, entry|
    configs = entry.params.except(:top_n).flat_map do |name, bounds|
      [{ name => bounds[:min] }, { name => bounds[:max] }]
    end

    [{}, *configs].each do |overrides|
      it "#{key} #{overrides} ranks its trimmed window like the full one" do
        strategy = strategy_for(key, overrides)
        trimmed = full_window.transform_values { |values| values.last(strategy.window_rows) }
        as_of = Date.new(2025, 12, 31)

        expect(strategy.score(trimmed, as_of)).to eq(strategy.score(full_window, as_of))
      end
    end
  end
end
