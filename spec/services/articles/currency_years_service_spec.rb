# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::CurrencyYearsService do
  let(:index) { create(:index, symbol: "^TEST", name: "Test Index") }
  let(:euro) { create(:foreign_exchange, symbol: "EURUSD=X", name: "EUR/USD") }

  let(:closes) do
    { Date.new(2021, 12, 31) => 100.0, Date.new(2022, 12, 30) => 110.0, Date.new(2023, 12, 29) => 121.0,
      Date.new(2024, 12, 31) => 133.1, Date.new(2025, 6, 30) => 133.1 }
  end
  let(:rates) do
    { Date.new(2022, 12, 30) => 1.0, Date.new(2023, 12, 29) => 1.25, Date.new(2024, 12, 31) => 1.0,
      Date.new(2025, 6, 27) => 1.1, Date.new(2025, 7, 1) => 2.0 }
  end

  before do
    seed_asset_values(index, closes.keys) { |date| { close: closes.fetch(date) } }
    seed_asset_values(euro, rates.keys) { |date| { close: rates.fetch(date) } }
  end

  it "sets each year's change in dollars beside the change once converted", :aggregate_failures do
    rows = described_class.call(symbol: "^TEST", currency: "EUR").rows

    expect(rows.map { |row| [row.year, row.dollars.round(1), row.ytd] }).to eq([[2023, 10.0, false], [2024, 10.0, false], [2025, 0.0, true]])
    expect(rows.map { |row| row.converted.round(1) }).to eq([-12.0, 37.5, -9.1])
  end

  it "tells what the dollar did against the currency", :aggregate_failures do
    result = described_class.call(symbol: "^TEST", currency: "EUR")

    expect(result.rows.map { |row| row.exchange.round(1) }).to eq([-20.0, 25.0, -9.1])
    expect([result.session_date, result.as_of]).to eq([Date.new(2025, 6, 30), Date.new(2025, 6, 27)])
  end

  context "with a pair quoted the other way round" do
    let(:euro) { create(:foreign_exchange, symbol: "USDCAD=X", name: "USD/CAD", base_currency: "USD", quote_currency: "CAD") }

    it "multiplies by its rate" do
      rows = described_class.call(symbol: "^TEST", currency: "CAD").rows

      expect(rows.map { |row| [row.converted.round(1), row.exchange.round(1)] }).to eq([[37.5, 25.0], [-12.0, -20.0], [10.0, 10.0]])
    end
  end

  it "averages the full years as a compound rate", :aggregate_failures do
    result = described_class.call(symbol: "^TEST", currency: "EUR")

    expect(result.average(:dollars)).to be_within(0.001).of(10.0)
    expect(result.average(:converted)).to be_within(0.001).of(10.0)
  end

  context "with the year's last close in dollars but not yet its euro rate" do
    let(:closes) { { Date.new(2025, 12, 31) => 100.0, Date.new(2026, 12, 31) => 110.0 } }
    let(:rates) { { Date.new(2025, 12, 31) => 1.0, Date.new(2026, 12, 30) => 1.1 } }

    it "keeps the year open" do
      expect(described_class.call(symbol: "^TEST", currency: "EUR").rows.map { |row| [row.year, row.ytd] }).to eq([[2026, true]])
    end
  end

  context "with a year the dollar series can't measure" do
    let(:closes) { { Date.new(2022, 12, 30) => 110.0, Date.new(2023, 12, 29) => 121.0, Date.new(2024, 6, 3) => 130.0, Date.new(2025, 6, 30) => 133.1 } }
    let(:rates) { { Date.new(2022, 12, 30) => 1.0, Date.new(2023, 12, 29) => 1.25, Date.new(2024, 6, 3) => 1.1 } }

    it "leaves that year out" do
      expect(described_class.call(symbol: "^TEST", currency: "EUR").rows.map(&:year)).to eq([2023])
    end
  end

  context "without the euro's history" do
    let(:euro) { create(:foreign_exchange, symbol: "GBPUSD=X", name: "GBP/USD", base_currency: "GBP") }

    it "returns nothing" do
      expect(described_class.call(symbol: "^TEST", currency: "EUR")).to be_nil
    end
  end
end
