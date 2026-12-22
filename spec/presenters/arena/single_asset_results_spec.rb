# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SingleAssetResults do
  def store(key, symbol, **fields)
    create(:arena_backtest, :example, example_key: key, example_symbol: symbol, **fields)
  end

  it "says what holding the asset gave only while every run covers the same days", :aggregate_failures do
    store("golden_cross", "SPY")
    store("breakout", "SPY")
    expect(described_class.build.holding("SPY")).to eq(105_000)

    store("rsi_30_70", "SPY", benchmark_return_pct: -12)
    expect(described_class.build.holding("SPY")).to be_nil
  end

  it "forgets an asset that is no longer tested" do
    store("golden_cross", "SPY")
    store("breakout", "SPY")
    stub_const("Arena::Example::ASSETS", %w[SPY TSLA])
    store("golden_cross", "TSLA")
    stub_const("Arena::Example::ASSETS", %w[SPY])

    expect(described_class.build.tally).to start_with("Of 2 tests")
  end
end
