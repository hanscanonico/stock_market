# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::AgentForm do
  describe "#strategy_options" do
    it "returns [label, key] pairs for every user-selectable strategy" do
      options = described_class.build.strategy_options

      expect(options).to include(["Mean Reverter", "oversold_rsi"], ["Momentum Rider", "momentum_5d"])
      expect(options.map(&:last)).to match_array(Arena::StrategyRegistry.keys - Arena::StrategyRegistry.claude_keys)
    end

    it "offers no house-only Claude strategy" do
      form = described_class.build

      expect(form.strategy_options.map(&:last)).not_to include("claude_haiku", "claude_sonnet", "claude_opus")
      expect(form.strategies_with_params.map(&:first)).not_to include("claude_opus")
    end
  end

  describe "#horizon_options" do
    it "returns one localized pair per competitive horizon" do
      options = described_class.build.horizon_options

      expect(options.map(&:last)).to eq(Arena::Agent::HORIZONS)
    end
  end

  describe "#selected_strategy_key" do
    it "prefers the submitted param" do
      form = described_class.build(params: { strategy_key: "random_monkey" })
      expect(form.selected_strategy_key).to eq("random_monkey")
    end

    it "falls back to the agent's strategy_key" do
      agent = build(:arena_agent, strategy_key: "momentum_5d")
      expect(described_class.build(agent: agent).selected_strategy_key).to eq("momentum_5d")
    end

    it "defaults to the first registered strategy for a blank new agent" do
      expect(described_class.build.selected_strategy_key).to eq(Arena::StrategyRegistry.keys.first)
    end
  end

  describe "#params_for" do
    it "returns each tunable knob with its default value and bounds" do
      rows = described_class.build.params_for("oversold_rsi")

      top_n = rows.find { |r| r[:key] == "top_n" }
      expect(top_n).to eq(key: "top_n", value: 5, min: 1, max: 10)
    end

    it "prefills a submitted config value over the default" do
      form = described_class.build(params: { config: { "top_n" => "8" } })
      top_n = form.params_for("oversold_rsi").find { |r| r[:key] == "top_n" }

      expect(top_n[:value]).to eq("8")
    end
  end

  describe "#public_selected?" do
    it "casts the submitted param" do
      expect(described_class.build(params: { public: "1" }).public_selected?).to be true
      expect(described_class.build(params: {}).public_selected?).to be_falsey
    end
  end

  describe "#frictionless_selected?" do
    it "is true for a checked param" do
      expect(described_class.build(params: { frictionless: "1" }).frictionless_selected?).to be true
    end

    it "falls back to the agent's stored config" do
      agent = build(:arena_agent, config: { "frictionless" => true })
      expect(described_class.build(agent: agent).frictionless_selected?).to be true
    end
  end
end
