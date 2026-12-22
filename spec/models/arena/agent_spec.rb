# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Agent do
  it "uses its slug as the URL param" do
    expect(create(:arena_agent, slug: "mean-reverter-week").to_param).to eq("mean-reverter-week")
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

  describe "#fee_schedule_for" do
    it "returns the category schedule for a normal agent" do
      agent = create(:arena_agent)
      expect(agent.fee_schedule_for("stock")).to eq(Arena::FeeSchedule.for("stock"))
    end

    context "with a frictionless agent" do
      it "returns FRICTIONLESS regardless of category" do
        agent = create(:arena_agent, :private_agent, config: { "frictionless" => true })
        expect(agent.fee_schedule_for("crypto")).to eq(Arena::FeeSchedule::FRICTIONLESS)
      end
    end
  end

  describe "slug generation" do
    it "derives a unique slug from the name" do
      user = create(:user, :pro)
      a = user.arena_agents.create!(name: "My Bot", strategy_key: "momentum_5d", horizon: "continuous")
      b = user.arena_agents.create!(name: "My Bot", strategy_key: "momentum_5d", horizon: "continuous")

      expect(a.slug).to eq("my-bot")
      expect(b.slug).to eq("my-bot-2")
    end

    it "avoids every word a route takes under /alpha-arena", :aggregate_failures do
      paths = Rails.application.routes.routes.map { |route| route.path.spec.to_s }
      words = paths.filter_map { |path| path[%r{\A(?:\(/:locale\))?/alpha-arena/(\w[\w-]*)}, 1] }.uniq

      expect(words).to include("agents", "backtests", "results")
      words.each do |word|
        agent = create(:user).arena_agents.create!(name: word, strategy_key: "momentum_5d", horizon: "continuous")
        expect(agent.slug).to eq("#{word}-agent")
      end
    end
  end

  describe "visibility / horizon validation" do
    it "requires a competitive horizon for a public agent" do
      agent = build(:arena_agent, :owned, public: true, horizon: "continuous")
      expect(agent).not_to be_valid
    end

    it "requires continuous for a private agent" do
      agent = build(:arena_agent, :owned, public: false, horizon: "week")
      expect(agent).not_to be_valid
    end

    it "lets only a private agent trade without costs" do
      free = { "frictionless" => true }

      expect(build(:arena_agent, :private_agent, config: free)).to be_valid
      expect(build(:arena_agent, :owned, config: free)).not_to be_valid
    end

    it "accepts a private continuous agent" do
      expect(build(:arena_agent, :private_agent)).to be_valid
    end
  end

  describe "per-user agent limit" do
    it "blocks creating more than the plan allows" do
      user = create(:user)
      create(:arena_agent, :private_agent, user: user)

      extra = build(:arena_agent, :private_agent, user: user)

      expect(extra).not_to be_valid
      expect(extra.errors[:base]).to eq(["your plan runs 1 live agent."])
    end
  end

  describe "#strategy_key inclusion" do
    it "rejects an unknown strategy" do
      expect(build(:arena_agent, strategy_key: "nope")).not_to be_valid
    end
  end
end
