# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::AgentCreationService do
  let(:user) { create(:user, :pro) }

  it "creates a private continuous agent by default" do
    agent = described_class.call(
      user: user,
      params: { name: "My Bot", strategy_key: "oversold_rsi", public: "0",
                config: { "top_n" => "3" } }
    )

    expect(agent).to be_persisted
    expect(agent.public?).to be false
    expect(agent.horizon).to eq("continuous")
    expect(agent.config["top_n"]).to eq(3)
  end

  it "creates a public agent with the chosen horizon" do
    agent = described_class.call(
      user: user,
      params: { name: "Public Bot", strategy_key: "momentum_5d", public: "1", horizon: "week" }
    )

    expect(agent.public?).to be true
    expect(agent.horizon).to eq("week")
  end

  it "refuses a house-only Claude strategy" do
    agent = described_class.call(
      user: user,
      params: { name: "Free Opus", strategy_key: "claude_opus", public: "1", horizon: "week" }
    )

    expect(agent).not_to be_persisted
    expect(agent.errors[:strategy_key]).to be_present
  end

  it "clamps params to the registry bounds and drops unknown keys" do
    agent = described_class.call(
      user: user,
      params: { name: "Clamp", strategy_key: "oversold_rsi", public: "0",
                config: { "top_n" => "999", "rsi_period" => "1", "bogus" => "5" } }
    )

    expect(agent.config["top_n"]).to eq(10) # max
    expect(agent.config["rsi_period"]).to eq(2) # min
    expect(agent.config).not_to have_key("bogus")
  end

  it "applies the frictionless toggle" do
    agent = described_class.call(
      user: user,
      params: { name: "Free", strategy_key: "momentum_5d", public: "0", frictionless: "1" }
    )

    expect(agent.config["frictionless"]).to be true
  end

  it "returns an unpersisted agent on invalid input" do
    agent = described_class.call(
      user: user,
      params: { name: "", strategy_key: "momentum_5d", public: "0" }
    )

    expect(agent).not_to be_persisted
  end

  describe "immediate start" do
    before { allow(Arena::OpenAgentRoundJob).to receive(:perform_later) }

    it "enqueues round opening for a private agent" do
      agent = described_class.call(
        user: user,
        params: { name: "Live Bot", strategy_key: "momentum_5d", public: "0", config: { top_n: "2" } }
      )

      expect(Arena::OpenAgentRoundJob).to have_received(:perform_later).with(agent)
    end

    it "does not enqueue for a public agent (it joins its cohort next turn)" do
      described_class.call(
        user: user,
        params: { name: "Cohort Bot", strategy_key: "momentum_5d", public: "1", horizon: "week" }
      )

      expect(Arena::OpenAgentRoundJob).not_to have_received(:perform_later)
    end

    context "with invalid input" do
      it "does not enqueue round opening" do
        described_class.call(user: user, params: { name: "", strategy_key: "momentum_5d", public: "0" })

        expect(Arena::OpenAgentRoundJob).not_to have_received(:perform_later)
      end
    end
  end
end
