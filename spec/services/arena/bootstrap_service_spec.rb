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

    goldbug = Arena::Agent.find_by(strategy_key: "goldbug", horizon: "day")
    expect(goldbug.config).to eq("universe_category" => "commodity")

    crypto_degen = Arena::Agent.find_by(strategy_key: "crypto_degen", horizon: "day")
    expect(crypto_degen.config).to eq("universe_category" => "crypto")
  end

  it "leaves config empty for strategies without a universe restriction" do
    described_class.call

    momentum = Arena::Agent.find_by(strategy_key: "momentum_5d", horizon: "day")
    expect(momentum.config).to eq({})
  end
end
