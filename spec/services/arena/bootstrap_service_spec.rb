# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::BootstrapService do
  it "creates one public house agent per strategy per competitive horizon" do
    agents = described_class.call

    expected = Arena::StrategyRegistry.keys.size * Arena::Agent::HORIZONS.size
    expect(agents.size).to eq(expected)
    expect(Arena::Agent.count).to eq(expected)
    expect(agents).to all(have_attributes(public: true, active: true))
    expect(agents.map(&:horizon).uniq).to match_array(Arena::Agent::HORIZONS)
    expect(agents.map(&:strategy_key).uniq).to match_array(Arena::StrategyRegistry.keys)
  end

  it "is idempotent — re-running creates no duplicates" do
    described_class.call

    expect { described_class.call }.not_to change(Arena::Agent, :count)
  end

  it "stamps the strategy's universe_category into config for niche strategies" do
    described_class.call

    goldbug = Arena::Agent.find_by(strategy_key: "goldbug", horizon: "week")
    expect(goldbug.config).to eq("universe_category" => "commodity")

    crypto_degen = Arena::Agent.find_by(strategy_key: "crypto_degen", horizon: "week")
    expect(crypto_degen.config).to eq("universe_category" => "crypto")
  end

  it "creates the Claude house agents on every horizon with the model in their name" do
    described_class.call

    claude = Arena::Agent.where(strategy_key: %w[claude_haiku claude_sonnet claude_opus])
    expect(claude.count).to eq(18)
    expect(claude.pluck(:name)).to include("Claude Haiku (Two Weeks)", "Claude Sonnet (Week)", "Claude Opus (Year)")
    expect(claude.find_by(slug: "claude-opus-two-months").strategy.model).to eq("claude-opus-5-5")
  end

  it "leaves config empty for strategies without a universe restriction" do
    described_class.call

    momentum = Arena::Agent.find_by(strategy_key: "momentum_5d", horizon: "week")
    expect(momentum.config).to eq({})
  end
end
