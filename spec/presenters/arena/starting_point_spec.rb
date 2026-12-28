# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StartingPoint do
  subject(:points) { described_class.all }

  it "offers the first four strategies, tested or not", :aggregate_failures do
    create(:arena_backtest, :example, example_key: "golden_cross")
    create(:arena_backtest, :example, example_key: "breakout", benchmark: [], benchmark_return_pct: nil)
    create(:arena_backtest, :example, example_key: "crypto_trend", example_symbol: "SPY")

    expect(points.map(&:name)).to eq(["Buy the dip", "Golden cross", "Breakout", "Crypto trend"])
    expect(points.select(&:test).map(&:key)).to eq(["golden_cross"])
  end

  it "draws the stake with the rules and simply held, at the last day of each month that both have" do
    create(:arena_backtest, :example, example_key: "golden_cross",
                                      equity: [["2025-03-03", 99_950.0], ["2025-03-28", 98_000.0], ["2025-03-31", 101_000.0], ["2025-04-29", 111_000.0], ["2025-04-30", 112_000.0]],
                                      benchmark: [["2025-03-03", 100_000.0], ["2025-03-28", 97_000.0], ["2025-03-31", 102_000.0], ["2025-04-29", 105_000.0]])

    expect(points.second.chart.readings.map { |point| [point.date.iso8601, point.amounts] })
      .to eq([["2025-03-03", [100_000, 100_000]], ["2025-03-31", [101_000, 102_000]], ["2025-04-29", [111_000, 105_000]]])
  end
end
