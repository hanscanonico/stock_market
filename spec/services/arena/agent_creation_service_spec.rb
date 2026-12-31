# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::AgentCreationService do
  include ActiveSupport::Testing::TimeHelpers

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

  it "creates a private agent for a form sent without a visibility" do
    agent = described_class.call(user: user, params: { name: "My Bot", strategy_key: "momentum_5d", horizon: "week" })

    expect(agent).to be_persisted
    expect(agent).to have_attributes(public?: false, horizon: "continuous")
  end

  it "creates a public agent with the chosen horizon" do
    agent = described_class.call(
      user: user,
      params: { name: "Public Bot", strategy_key: "momentum_5d", public: "1", horizon: "week" }
    )

    expect(agent.public?).to be true
    expect(agent.horizon).to eq("week")
  end

  context "with the user's own rules" do
    let(:rule) { { "indicator_kind" => "rsi", "period" => "14", "output" => "value", "comparator" => "is_below", "threshold" => "30" } }

    def create_with(config)
      described_class.call(user: user, params: { name: "Mine", strategy_key: "custom_rules", public: "0", config: config })
    end

    it "trades only the chosen assets, with no more places than assets" do
      %w[NVDA MSFT].each { |symbol| create(:stock, symbol: symbol, asset_values_count: 2) }
      agent = create_with("top_n" => "5", "symbols" => ["NVDA", "", "MSFT"], "buy" => { "0" => rule })

      expect(agent).to be_persisted
      expect(agent.config).to include("top_n" => 2, "symbols" => %w[MSFT NVDA])
      expect(Arena::UniverseService.candidates(agent).pluck(:symbol)).to match_array(%w[MSFT NVDA])
    end

    it "refuses an asset that is no longer quoted, which a backtest may still replay", :aggregate_failures do
      travel_to Time.utc(2026, 12, 24, 18)
      { "MKTX" => "2026-12-21", "HOLX" => "2026-04-07", "NVDA" => "2026-12-23" }
        .each { |symbol, date| create(:stock, symbol: symbol, asset_values_count: 2, current_price_date: date) }
      config = { "symbols" => %w[MKTX NVDA HOLX], "buy" => { "0" => rule } }
      agent = create_with(config)

      expect(agent).not_to be_persisted
      expect(agent.errors.full_messages).to eq(["HOLX and MKTX are no longer quoted, so an agent could never trade them. Choose other assets."])
      expect(create_with(config.merge("symbols" => ["MKTX"])).errors.full_messages.sole).to start_with("MKTX is no longer quoted")
      expect(Arena::Rulebook.build(config)).to be_valid
      expect(create_with(config.merge("symbols" => ["NVDA"]))).to be_persisted
    end

    it "keeps the filled rows, wherever they sit in the form" do
      agent = create_with("top_n" => "4", "category" => "crypto",
                          "buy" => { "0" => { "indicator_kind" => "" }, "1" => rule }, "sell" => { "0" => { "indicator_kind" => "" } })

      expect(agent).to be_persisted
      expect(agent.config).to include("top_n" => 4, "category" => "crypto", "sell" => [])
      expect(agent.rulebook.buy.sole).to have_attributes(indicator_kind: "rsi", period: 14, threshold: 30)
    end

    it "says which rule is wrong rather than saving it" do
      agent = create_with("buy" => { "0" => rule, "1" => rule.merge("threshold" => "") })

      expect(agent).not_to be_persisted
      expect(agent.errors.full_messages.to_sentence).to include("2")
    end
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
    it "enqueues round opening for a private agent" do
      agent = described_class.call(
        user: user,
        params: { name: "Live Bot", strategy_key: "momentum_5d", public: "0", config: { top_n: "2" } }
      )

      expect(Arena::OpenAgentRoundJob).to have_been_enqueued.with(agent)
    end

    it "does not enqueue for a public agent (it joins its cohort next turn)" do
      expect do
        described_class.call(
          user: user,
          params: { name: "Cohort Bot", strategy_key: "momentum_5d", public: "1", horizon: "week" }
        )
      end.not_to have_enqueued_job(Arena::OpenAgentRoundJob)
    end

    context "with invalid input" do
      it "does not enqueue round opening" do
        expect do
          described_class.call(user: user, params: { name: "", strategy_key: "momentum_5d", public: "0" })
        end.not_to have_enqueued_job(Arena::OpenAgentRoundJob)
      end
    end
  end
end
