# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::BootstrapService do
  it "creates one public house agent per strategy per competitive horizon" do
    agents = described_class.call

    expected = Arena::StrategyRegistry.house_keys.size * Arena::Agent::HORIZONS.size
    expect(agents.size).to eq(expected)
    expect(Arena::Agent.count).to eq(expected)
    expect(agents).to all(have_attributes(public: true, active: true))
    expect(agents.map(&:horizon).uniq).to match_array(Arena::Agent::HORIZONS)
    expect(agents.map(&:strategy_key).uniq).to match_array(Arena::StrategyRegistry.house_keys)
  end

  it "is idempotent — re-running creates no duplicates" do
    described_class.call

    expect { described_class.call }.not_to change(Arena::Agent, :count)
  end

  it "creates the Claude house agents on every horizon with the model in their name" do
    described_class.call

    claude = Arena::Agent.where(strategy_key: %w[claude_haiku claude_sonnet claude_opus])
    expect(claude.count).to eq(18)
    expect(claude.pluck(:name)).to include("Claude Haiku (Two Weeks)", "Claude Sonnet (Week)", "Claude Opus (Year)")
    expect(claude.find_by(slug: "claude-opus-two-months").strategy.model).to eq("claude-opus-5-5")
  end

  it "saves no config, so house agents read their registry defaults live" do
    described_class.call

    expect(Arena::Agent.distinct.pluck(:config)).to eq([{}])
  end
end
