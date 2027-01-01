# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SingleAssetResults do
  def store(key, symbol, traits: [], **fields)
    create(:arena_backtest, :example, *traits, example_key: key, example_symbol: symbol, **fields)
  end

  it "says what holding the asset gave only while every run covers the same days", :aggregate_failures do
    store("golden_cross", "SPY")
    store("breakout", "SPY")
    expect(described_class.build.holding("SPY")).to eq(105_000)

    store("rsi_30_70", "SPY", benchmark_return_pct: -12)
    expect(described_class.build.holding("SPY")).to be_nil
  end

  it "counts the tests that held their asset at the last close" do
    store("golden_cross", "SPY", sides: { "2025-03-05" => "buy" })
    store("breakout", "SPY", sides: { "2025-03-05" => "buy", "2025-03-20" => "sell" })
    store("golden_cross", "QQQ", sides: { "2025-03-06" => "buy" })
    store("breakout", "QQQ")

    expect(described_class.build.holding_tally).to eq("At the last close, 2 of them held their asset.")
  end

  it "doesn't say where a strategy stands while its result is behind the others on the asset" do
    store("golden_cross", "SPY", sides: { "2025-03-05" => "buy" })
    store("breakout", "SPY", sides: { "2025-03-05" => "buy" }, data_through: Date.new(2025, 4, 29))
    results = described_class.build
    late = results.result(Arena::RuleTemplate.find("breakout"), "SPY")

    expect(results.stance(late)).to be_nil
    expect(results.holding_tally).to eq("At the last close, 1 of them held its asset.")
  end

  it "forgets an asset that is no longer tested" do
    store("golden_cross", "SPY")
    store("breakout", "SPY")
    stub_const("Arena::Example::ASSETS", %w[SPY TSLA])
    store("golden_cross", "TSLA")
    stub_const("Arena::Example::ASSETS", %w[SPY])

    expect(described_class.build.tally).to start_with("Of 2 tests")
  end

  describe "#same_fall_tally" do
    before do
      store("golden_cross", "SPY", traits: [:calmer])
      store("breakout", "SPY", traits: [:calmer], equity: [["2024-01-02", 100_000.0], ["2024-07-01", 80_000.0], ["2026-01-02", 115_000.0]])
    end

    let(:terms) { "That cash earns nothing, and “about as well” means within half a point a year." }

    it "counts those that made less than holding and fell less, and did better than the mix that fell as much" do
      store("rsi_30_70", "SPY", same_fall_share_pct: 50, same_fall_value: 100_000)

      expect(described_class.build.same_fall_tally)
        .to eq("Of the 2 that made less than holding with a smaller worst drop, 1 did better than a mix of their asset and cash " \
               "that fell as much, picked afterwards. #{terms}")
    end

    it "counts those that did about as well, in both languages", :aggregate_failures do
      Arena::Backtest.where(example_key: "breakout").delete_all
      store("rsi_30_70", "SPY", traits: [:calmer], equity: [["2024-01-02", 100_000.0], ["2024-07-01", 80_000.0], ["2026-01-02", 108_500.0]])

      expect(described_class.build.same_fall_tally).to include("none did better than a mix of their asset and cash " \
                                                               "that fell as much, picked afterwards, and 1 did about as well.")
      expect(I18n.with_locale(:fr) { described_class.build.same_fall_tally })
        .to include("aucun n'a fait mieux qu'un mélange de leur actif et de liquidités qui a autant baissé, choisi après coup, " \
                    "et 1 a fait à peu près aussi bien. Ces liquidités ne rapportent rien")
    end

    it "speaks of a single test as one, in both languages", :aggregate_failures do
      Arena::Backtest.where(example_key: "breakout").delete_all

      expect(described_class.build.same_fall_tally)
        .to eq("The one that made less than holding with a smaller worst drop did worse than a mix of its asset and cash " \
               "that fell as much, picked afterwards. #{terms}")
      expect(I18n.with_locale(:fr) { described_class.build.same_fall_tally }).to start_with("Le seul qui a rapporté moins")
    end

    it "writes one that did better in the singular, in French" do
      store("rsi_30_70", "SPY", same_fall_share_pct: 50, same_fall_value: 100_000)

      expect(I18n.with_locale(:fr) { described_class.build.same_fall_tally }).to include(", 1 a fait mieux qu'un mélange")
    end

    it "waits for every test that fell less to have its mix" do
      store("rsi_30_70", "SPY")

      expect(described_class.build.same_fall_tally).to be_nil
    end
  end
end
