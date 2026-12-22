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
    expect(tests.rows.second).to have_attributes(value: 105_000, example: nil)
    expect(tests.tally).to eq("1 of the 2 beat simply holding.")
  end

  it "leaves out a strategy whose renewal failed, as it covers other days" do
    store("golden_cross", 2)
    store("breakout", 12)
    store("rsi_30_70", 50, ends_on: Arena::Backtest.maximum(:ends_on) - 7)

    expect(described_class.for(asset).rows.map(&:name)).to eq(["Breakout", "Simply holding", "Golden cross"])
  end

  it "has nothing to compare with a single result, or for another asset", :aggregate_failures do
    store("golden_cross", 2)

    expect(described_class.for(asset)).to be_nil
    expect(described_class.for(create(:stock, symbol: "IBM"))).to be_nil
  end
end
