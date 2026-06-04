# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Agent do
  it "uses its slug as the URL param" do
    expect(create(:arena_agent, slug: "mean-reverter-day").to_param).to eq("mean-reverter-day")
  end

  it "builds its strategy from the registry" do
    agent = create(:arena_agent, strategy_key: "momentum_5d")

    expect(agent.strategy).to be_a(Arena::Strategies::Momentum5d)
  end

  describe "#wins and #average_return" do
    it "aggregates settled rounds" do
      agent = create(:arena_agent)
      create(:arena_round, :settled, agent: agent, rank: 1, return_pct: 8, status: "settled")
      create(:arena_round, :settled, agent: agent, rank: 3, return_pct: 2, status: "settled")

      expect(agent.wins).to eq(1)
      expect(agent.average_return).to eq(5)
    end
  end
end
