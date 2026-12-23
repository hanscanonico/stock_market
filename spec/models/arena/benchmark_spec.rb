# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Benchmark do
  let(:spy) { create(:etf, symbol: "SPY") }
  let(:dates) { [Date.new(2025, 3, 3), Date.new(2025, 3, 4), Date.new(2025, 3, 8), Date.new(2025, 3, 10)] }

  def spy_closes(closes)
    closes.each { |date, close| create(:stock_value, asset: spy, date: Date.iso8601(date), base_price: close) }
  end

  describe ".symbol_for" do
    it "benchmarks a broad strategy against SPY" do
      expect(described_class.symbol_for(Arena::Agent.new(strategy_key: "momentum_5d"))).to eq("SPY")
    end

    it "benchmarks Gold Bug against gold and Crypto Degen against bitcoin" do
      expect(described_class.symbol_for(Arena::Agent.new(strategy_key: "goldbug"))).to eq("GC=F")
      expect(described_class.symbol_for(Arena::Agent.new(strategy_key: "crypto_degen"))).to eq("BTC-USD")
    end

    it "benchmarks a rulebook by the category it trades" do
      crypto = Arena::Agent.new(strategy_key: "custom_rules", config: { "category" => "crypto" })
      any = Arena::Agent.new(strategy_key: "custom_rules", config: {})

      expect([crypto, any].map { |agent| described_class.symbol_for(agent) }).to eq(%w[BTC-USD SPY])
    end

    it "benchmarks chosen assets against the only one, or by the category they share" do
      %w[ETH-USD SOL-USD].each { |symbol| create(:crypto, symbol: symbol) }
      create(:stock, symbol: "NVDA")
      chosen = [%w[NVDA], %w[ETH-USD SOL-USD], %w[ETH-USD NVDA]].map do |symbols|
        described_class.symbol_for(Arena::Agent.new(strategy_key: "custom_rules", config: { "symbols" => symbols }))
      end

      expect(chosen).to eq(%w[NVDA BTC-USD SPY])
    end
  end

  describe ".series" do
    def series(symbol: "SPY")
      described_class.series(dates, symbol: symbol)
    end

    it "values $100k bought at the first day's close, carrying the last close over days without a bar" do
      spy_closes("2025-03-03" => 200, "2025-03-04" => 210, "2025-03-07" => 190, "2025-03-10" => 220)

      expect(series).to eq([[dates[0], 100_000], [dates[1], 105_000], [dates[2], 95_000], [dates[3], 110_000]])
    end

    it "counts in dollars for an asset quoted in another currency" do
      airbus = create(:stock, symbol: "AIR.PA", currency: "EUR")
      euro = create(:asset, symbol: "EURUSD=X", currency: "USD",
                            assetable: build(:assets_foreign_exchange, base_currency: "EUR", quote_currency: "USD"))
      { airbus => [100, 110], euro => [1.0, 1.2] }.each do |asset, closes|
        [dates.first, dates.last].zip(closes) do |date, close|
          create(:stock_value, asset: asset, date: date, open: close, high: close, low: close, close: close)
        end
      end

      expect(series(symbol: "AIR.PA").last).to eq([dates.last, 132_000])
    end

    it "is empty for a benchmark with no bar on or before the first day" do
      spy_closes("2025-03-04" => 200)

      expect(series).to eq([])
    end

    it "is empty for a benchmark that stopped quoting long before the first day" do
      spy_closes("2025-01-06" => 200)

      expect(series).to eq([])
    end

    it "is empty for a benchmark that stops quoting on the way" do
      spy_closes("2025-03-03" => 200)

      expect(described_class.series([dates.first, dates.first + 15])).to eq([])
    end

    it "is empty for no dates" do
      expect(described_class.series([])).to eq([])
    end

    it "is empty for an unknown symbol" do
      expect(series(symbol: "NOPE")).to eq([])
    end
  end

  describe "live runs, dated a day after their closes until November 22, 2026" do
    let(:dates) { [Date.new(2026, 11, 20), Date.new(2026, 11, 23), Date.new(2026, 11, 24)] }

    before { spy_closes("2026-11-19" => 100, "2026-11-20" => 200, "2026-11-23" => 110, "2026-11-24" => 120) }

    it "values the index at those closes, beside the dates of the runs" do
      expect(described_class.live_series(dates)).to eq(dates.zip([100_000, 110_000, 120_000]))
    end

    it "measures its return between them" do
      benchmark = described_class.new(from: dates.first, to: dates.last)

      expect(benchmark.live_return_pct(from: dates.first, to: dates.last)).to eq(20)
    end

    it "is empty without a price" do
      expect(described_class.live_series([Date.new(2025, 3, 3)])).to eq([])
    end
  end

  describe "#return_pct" do
    subject(:benchmark) { described_class.new(from: dates.first, to: dates.last) }

    it "is the price change between two days, reading a weekend at Friday's close" do
      spy_closes("2025-03-03" => 200, "2025-03-07" => 190)

      expect(benchmark.return_pct(from: Date.new(2025, 3, 3), to: Date.new(2025, 3, 8))).to eq(-5)
    end

    it "is unknown without a price on the first day" do
      spy_closes("2025-03-07" => 190)

      expect(benchmark.return_pct(from: Date.new(2025, 3, 3), to: Date.new(2025, 3, 8))).to be_nil
    end
  end
end
