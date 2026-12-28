# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StrategyRegistry do
  def series(closes)
    closes.map { |close| instance_double(Assets::Value, close: close.to_d) }
  end

  let(:window) do
    bars = Array.new(Arena::RecentWindowService::DEFAULT_ROWS) do |i|
      Assets::Value.new(date: Date.new(2025, 1, 1) + i, close: 100 + Math.sin(i), volume: 1_000 + i)
    end
    { build_stubbed(:asset, symbol: "WAVE") => bars }
  end

  it "registers twelve house strategies, and four that come from their owners" do
    expect(described_class.house_keys.size).to eq(12)
    expect(described_class.keys - described_class.house_keys).to eq(%w[custom_rules fixed_mix rotation assistant_picks])
  end

  it "names what users bring in the visitor's language, and every other strategy", :aggregate_failures do
    expect(%w[custom_rules fixed_mix rotation assistant_picks].map { |key| described_class.label_for(key) })
      .to eq(["Custom rules", "Fixed mix", "Rotation", "AI assistant's picks"])
    expect(I18n.with_locale(:fr) { described_class.label_for("custom_rules") }).to eq("Règles personnalisées")
    expect(described_class.house_keys.map { |key| described_class.label_for(key) }).to all(be_present)
  end

  described_class::REGISTRY.each do |key, entry|
    describe "the #{key} entry" do
      it "keeps every default within its bounds" do
        entry.params.each_value do |bounds|
          expect(bounds[:default]).to be_between(bounds[:min], bounds[:max])
        end
      end

      it "keeps fixed settings out of the tunable params" do
        expect(entry.fixed.keys & entry.params.keys).to be_empty
      end

      it "names a valid universe or none" do
        expect([nil, *Asset::CATEGORIES]).to include(entry.universe_category)
      end

      it "builds a strategy that reads every setting from its defaults" do
        strategy = entry.klass.new(config: entry.defaults)

        expect(strategy.top_n).to eq(entry.defaults.fetch(:top_n, 0))
        if entry.house_only
          expect(strategy.model).to eq(entry.fixed.fetch(:model))
        elsif !entry.recipe && !entry.takes_picks
          expect { strategy.score(window.transform_values { it.last(strategy.window_rows) }, Date.new(2025, 12, 31)) }
            .not_to raise_error
        end
      end
    end
  end

  describe ".fetch" do
    it "narrows Gold Bug to commodities with a 20-day momentum lookback" do
      entry = described_class.fetch(:goldbug)

      expect(entry).to have_attributes(klass: Arena::Strategies::Momentum5d, universe_category: "commodity")
      expect(entry.defaults).to eq(top_n: 5, lookback: 20)
    end

    it "narrows Crypto Degen to crypto with a 3-day momentum lookback" do
      entry = described_class.fetch(:crypto_degen)

      expect(entry).to have_attributes(klass: Arena::Strategies::Momentum5d, universe_category: "crypto")
      expect(entry.defaults).to eq(top_n: 5, lookback: 3)
    end

    it "gives each Claude agent its model as a fixed setting" do
      expect(described_class.fetch(:claude_opus)).to have_attributes(
        klass: Arena::Strategies::Claude, params: {}, fixed: { top_n: 5, model: "claude-opus-5-6" }
      )
    end
  end

  describe ".replayable?" do
    it "leaves out what is decided day by day, by Claude or by an assistant" do
      expect(described_class.keys.reject { |key| described_class.replayable?(key) }).to match_array(described_class.claude_keys + ["assistant_picks"])
    end
  end

  describe ".claude_keys" do
    it "lists the three Claude strategies" do
      expect(described_class.claude_keys).to match_array(%w[claude_haiku claude_sonnet claude_opus])
    end
  end

  describe ".config_for" do
    it "clamps submitted params to the entry's bounds and fills the rest from defaults" do
      config = described_class.config_for("goldbug", { "top_n" => "99", "lookback" => "" })

      expect(config).to eq("top_n" => 10, "lookback" => 20, "frictionless" => false)
    end

    it "accepts symbol keys" do
      expect(described_class.config_for(:momentum_5d, { lookback: "0" })).to include("lookback" => 1)
    end

    it "records the frictionless choice" do
      expect(described_class.config_for("momentum_5d", {}, frictionless: "1")).to include("frictionless" => true)
    end

    it "persists no fixed settings and no universe" do
      expect(described_class.config_for("crypto_degen", {}).keys).to contain_exactly("top_n", "lookback", "frictionless")
    end

    it "keeps no more places than chosen assets" do
      holdings = [%w[AAPL], %w[AAPL MSFT NVDA], []].map do |symbols|
        described_class.config_for("custom_rules", { "top_n" => "2", "symbols" => symbols })["top_n"]
      end

      expect(holdings).to eq([1, 2, 2])
    end

    it "returns an empty config for an unknown key" do
      expect(described_class.config_for("nope", { "top_n" => "3" })).to eq({})
    end
  end

  describe ".build" do
    it "lets the agent's saved config override the live defaults" do
      agent = build(:arena_agent, strategy_key: "goldbug", config: { "lookback" => 7 })
      strategy = described_class.build(agent)

      up = instance_double(Asset, symbol: "GOLD")
      down = instance_double(Asset, symbol: "TIN")
      ranked = strategy.score({ up => series([*[100] * 7, 120]), down => series([*[100] * 7, 90]) }, Date.current)

      expect(strategy.window_rows).to eq(8)
      expect(ranked.pluck(:asset)).to eq([up, down])
    end
  end
end
