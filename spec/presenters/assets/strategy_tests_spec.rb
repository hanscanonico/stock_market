# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::StrategyTests do
  let(:asset) { Asset.find_by!(symbol: "SPY") }

  def store(key, return_pct, **fields)
    create(:arena_backtest, :example, example_key: key, example_symbol: "SPY", total_return_pct: return_pct,
                                      final_value: 100_000 + (1_000 * return_pct), benchmark_return_pct: 5, **fields)
  end

  it "ranks the strategies with simply holding, best first", :aggregate_failures do
    store("golden_cross", 2)
    store("breakout", 12, max_drawdown_pct: -8)
    tests = described_class.for(asset)

    expect(tests.rows.map(&:name)).to eq(["Breakout", "Simply holding", "Golden cross"])
    expect(tests.rows.first).to have_attributes(value: 112_000, drop: -8, example: have_attributes(symbol: "SPY"))
    expect(tests.rows.second).to have_attributes(value: 105_000, drop: -30, example: nil)
    expect(tests.tally).to eq("1 of the 2 beat simply holding.")
  end

  it "says which strategies held the asset at the last close, and from which day", :aggregate_failures do
    store("golden_cross", 2, sides: { "2025-03-10" => "buy", "2025-04-02" => "sell" })
    store("breakout", 12, sides: { "2025-04-03" => "buy" })
    tests = described_class.for(asset)

    expect(tests.rows.map(&:stance)).to eq([Arena::Stance.new(held: true, since: Date.new(2025, 4, 3)), nil,
                                            Arena::Stance.new(held: false, since: Date.new(2025, 4, 2))])
    expect(tests.holding_tally).to eq("On the last day, 1 of the 2 held it.")
  end

  it "leaves out a strategy renewed on another day than the rest, before or after", :aggregate_failures do
    store("golden_cross", 2)
    store("breakout", 12)
    late = store("rsi_30_70", 50)

    [-7, 1].each do |days|
      late.update!(ends_on: Date.new(2025, 4, 30) + days)
      expect(described_class.for(asset).rows.map(&:name)).to eq(["Breakout", "Simply holding", "Golden cross"])
      expect(described_class.for(asset).left_out_note).to start_with("1 other strategy is left out")
    end
  end

  it "keeps strategies that made the same in the same order" do
    store("golden_cross", 12)
    store("breakout", 12)
    Arena::Backtest.find_by!(example_key: "breakout").touch

    expect(described_class.for(asset).ranked.map(&:name)).to eq(["Breakout", "Golden cross"])
  end

  it "leaves out a run without a benchmark and a strategy we no longer offer" do
    store("rsi_30_70", 50, benchmark_return_pct: nil)
    store("golden_cross", 2)
    store("breakout", 12)
    store("macd_crossover", 60).update_columns(example_key: "retired")

    expect(described_class.for(asset).rows.map(&:name)).to eq(["Breakout", "Simply holding", "Golden cross"])
  end

  it "has nothing to compare with a single result, or for another asset", :aggregate_failures do
    store("golden_cross", 2)

    expect(described_class.for(asset)).to be_nil
    expect(described_class.for(create(:stock, symbol: "IBM"))).to be_nil
  end
end
