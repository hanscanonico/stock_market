# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::BenchmarkSeriesService do
  let(:spy) { create(:etf, symbol: "SPY") }
  let(:dates) { [Date.new(2025, 3, 3), Date.new(2025, 3, 4), Date.new(2025, 3, 8), Date.new(2025, 3, 10)] }

  describe ".symbol_for" do
    it "takes the strategy's own benchmark from the registry" do
      own = Arena::StrategyRegistry::REGISTRY.transform_values(&:benchmark_symbol).compact

      expect(own).to eq(goldbug: "GC=F", crypto_degen: "BTC-USD")
    end

    it "benchmarks a broad strategy against SPY" do
      expect(described_class.symbol_for(Arena::Agent.new(strategy_key: "momentum_5d"))).to eq("SPY")
    end

    it "benchmarks Gold Bug against gold and Crypto Degen against bitcoin" do
      expect(described_class.symbol_for(Arena::Agent.new(strategy_key: "goldbug"))).to eq("GC=F")
      expect(described_class.symbol_for(Arena::Agent.new(strategy_key: "crypto_degen"))).to eq("BTC-USD")
    end
  end

  it "values $100k bought at the first day's close, carrying the last close over days without a bar" do
    { Date.new(2025, 3, 3) => 200, Date.new(2025, 3, 4) => 210, Date.new(2025, 3, 7) => 190,
      Date.new(2025, 3, 10) => 220 }.each { |date, close| create(:stock_value, asset: spy, date: date, base_price: close) }

    series = described_class.call(symbol: "SPY", dates: dates)

    expect(series).to eq([[dates[0], 100_000], [dates[1], 105_000], [dates[2], 95_000], [dates[3], 110_000]])
  end

  it "returns nothing for a benchmark with no bar on or before the first day" do
    create(:stock_value, asset: spy, date: Date.new(2025, 3, 4), base_price: 200)

    expect(described_class.call(symbol: "SPY", dates: dates)).to eq([])
  end

  it "returns nothing for an unknown symbol" do
    expect(described_class.call(symbol: "NOPE", dates: dates)).to eq([])
  end
end
