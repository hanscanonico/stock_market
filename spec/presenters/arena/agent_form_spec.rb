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
      expect(form.strategy_groups.pluck(:key)).not_to include("claude_opus")
    end
  end

  describe "#name" do
    it "is that of the strategy it starts from until it gets its own", :aggregate_failures do
      expect(described_class.build(params: { template: "golden_cross" }).name).to eq("Golden cross")
      expect(described_class.build(params: { template: "golden_cross", name: "" }).name).to eq("")
      expect(described_class.build.name).to be_nil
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

    it "opens a new agent on the first example, its rules filled in" do
      form = described_class.build
      shown, others = form.rule_rows(:buy)

      aggregate_failures do
        expect(form.selected_strategy_key).to eq("custom_rules")
        expect(form.template).to eq(Arena::RuleTemplate.default)
        expect([shown, others].map { |rows| rows.map(&:indicator_kind) }).to eq([%w[price rsi], [nil]])
        expect(shown.first).to have_attributes(compare_kind: "sma", compare_period: 200)
      end
    end

    it "takes a named example's rules and number of holdings" do
      form = described_class.build(params: { template: "crypto_trend" })

      expect(form.rulebook.category).to eq("crypto")
      expect(form.params_for("custom_rules")).to eq([{ key: "top_n", value: 3, min: 1, max: 10 }])
    end

    it "keeps rules that were submitted wrong, as they were typed" do
      rule = { "indicator_kind" => "price", "comparator" => "is_above", "compare_kind" => "sma", "compare_period" => "50" }
      form = described_class.build(params: { strategy_key: "custom_rules", config: { "buy" => { "0" => rule }, "sell" => {} } })

      expect(form.template).to be_nil
      expect(form.rule_rows(:buy).first).to contain_exactly(
        have_attributes(indicator_kind: "price", compare_kind: "sma", compare_period: 50)
      )
    end

    it "shows a first row to buy, but none to sell, for rules without any", :aggregate_failures do
      form = described_class.build(params: { strategy_key: "custom_rules", config: { "buy" => {} } })

      expect(form.rule_rows(:buy).map(&:size)).to eq([1, 2])
      expect(form.rule_rows(:sell).map(&:size)).to eq([0, 2])
    end
  end

  describe "a mix" do
    def rows(form) = form.mix_rows.map { |rows| rows.map { |part| [part.symbol, part.percent] } }

    it "opens on the guide's 60/40, with room for more", :aggregate_failures do
      shown, more = rows(described_class.build)

      expect(shown).to eq([["VTI", 60.0], ["BND", 40.0], [nil, nil], [nil, nil]])
      expect(more).to eq([[nil, nil]] * 6)
    end

    it "keeps what was submitted, as it was typed", :aggregate_failures do
      parts = [%w[SPY 60], ["", "5"], %w[IEF x]].map { |symbol, percent| { "symbol" => symbol, "percent" => percent } }
      submitted = parts.each_with_index.to_h { |part, index| [index.to_s, part] }
      form = described_class.build(params: { strategy_key: "fixed_mix", config: { "mix" => submitted, "rebalance" => "never" } })

      expect(rows(form).first).to eq([["SPY", 60.0], [nil, 5.0], ["IEF", "x"], [nil, nil]])
      expect(form.mix.rebalance).to eq("never")
      expect(form.selected_config["mix"]).to eq(submitted)
    end

    it "shows every row of a long one" do
      parts = Array.new(7) { |n| { "symbol" => "S#{n}", "percent" => 10 } }
      form = described_class.build(params: { strategy_key: "fixed_mix", config: { "mix" => parts } })

      expect(rows(form).map(&:size)).to eq([7, 3])
    end
  end

  describe "a rotation" do
    before { %w[XLE XLK BND].each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) } }

    def settings(form) = form.params_for("rotation").to_h { |row| [row[:key], row[:value]] }

    it "opens on the sectors, with cash to fall back on", :aggregate_failures do
      form = described_class.build

      expect(form.rotation).to have_attributes(listed: Arena::Rotation::SECTORS, rebalance: "month", refuge: "cash")
      expect(form.rotation_assets.map(&:symbol)).to match_array(%w[XLE XLK])
      expect(form.refuge_assets).to be_empty
      expect(settings(form)).to eq("top_n" => 3, "months" => 6)
    end

    it "opens on them beside the settings of another strategy, or without any", :aggregate_failures do
      [{ strategy_key: "fixed_mix", config: { "rebalance" => "never" } }, { strategy_key: "rotation" }].each do |params|
        expect(described_class.build(params: params).rotation).to have_attributes(listed: Arena::Rotation::SECTORS, rebalance: "month")
      end
    end

    it "keeps what was submitted, without the sectors", :aggregate_failures do
      submitted = { "symbols" => ["", "XLK"], "rebalance" => "week", "refuge" => "BND", "top_n" => "1", "months" => "" }
      form = described_class.build(params: { strategy_key: "rotation", config: submitted })

      expect(form.rotation).to have_attributes(listed: %w[XLK], rebalance: "week", refuge: "BND")
      expect(form.refuge_assets.map(&:symbol)).to eq(%w[BND])
      expect(settings(form)).to eq("top_n" => "1", "months" => 6)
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

  describe "#selected_horizon" do
    it "opens on a linked round length" do
      expect(described_class.build(params: { horizon: "month" }).selected_horizon).to eq("month")
    end

    it "keeps a failed agent's submitted round length, or its own" do
      agent = build(:arena_agent, :private_agent)

      expect(described_class.build(agent: agent, params: { horizon: "two_months" }).selected_horizon).to eq("two_months")
      expect(described_class.build(agent: agent, params: {}).selected_horizon).to eq("continuous")
    end

    it "ignores a round length that is not one" do
      agent = build(:arena_agent, horizon: "year")

      [nil, "continuous", "fortnight", ["month"], { "a" => "month" }].each do |junk|
        expect(described_class.build(agent: agent, params: { horizon: junk }).selected_horizon).to eq("year")
      end
    end
  end

  describe "#public_selected?" do
    it "casts the submitted param for someone who may publish" do
      expect(described_class.build(params: { public: "1" }, can_publish: true).public_selected?).to be true
      expect(described_class.build(params: {}, can_publish: true)).not_to be_public_selected
    end

    it "stays private for someone who may not publish, whatever the link asks" do
      expect(described_class.build(params: { public: "1" })).not_to be_public_selected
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
