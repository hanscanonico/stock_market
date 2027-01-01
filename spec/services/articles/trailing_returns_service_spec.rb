# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::TrailingReturnsService do
  let(:as_of) { Date.new(2026, 10, 23) }
  let(:index) { create(:index, symbol: "^TEST", name: "Test Index") }
  let(:young) { create(:stock, symbol: "YNG", name: "Young Stock") }

  before do
    seed_asset_values(index, [as_of.years_ago(10), as_of.years_ago(1), as_of]) do |date|
      { close: { as_of.years_ago(10) => 50.0, as_of.years_ago(1) => 160.0 }.fetch(date, 200.0) }
    end
    seed_asset_values(young, [as_of.years_ago(1), as_of]) { |date| { close: date == as_of ? 110.0 : 100.0 } }
  end

  it "measures every series to the same end date" do
    result = described_class.call(symbols: ["^TEST", "YNG"], years: [1, 10])

    expect(result.as_of).to eq(as_of)
    expect(result.series.map(&:symbol)).to eq(["^TEST", "YNG"])
  end

  it "ends at the oldest of the series' latest closes" do
    seed_asset_values(create(:stock, symbol: "LAG", name: "Lagging Stock"), [as_of - 3]) { { close: 10.0 } }

    expect(described_class.call(symbols: ["^TEST", "LAG"], years: [1]).as_of).to eq(as_of - 3)
  end

  it "ends every period on the day asked for, at the close on or before it", :aggregate_failures do
    result = described_class.call(symbols: ["^TEST"], years: [9], to: as_of.years_ago(1) + 3)

    expect(result.as_of).to eq(as_of.years_ago(1) + 3)
    expect(result.rows.first.cells["^TEST"].total).to be_within(0.001).of(220.0)
  end

  it "reads by asset from the fifth one", :aggregate_failures do
    symbols = ["^TEST", "YNG"] + create_list(:stock, 3).map(&:symbol)

    expect(described_class.call(symbols: symbols, years: [1])).to be_by_asset
    expect(described_class.call(symbols: symbols.first(4), years: [1])).not_to be_by_asset
  end

  it "reports the total and annualized change per period" do
    ten_years = described_class.call(symbols: ["^TEST"], years: [10]).rows.first.cells["^TEST"]

    expect(ten_years.total).to be_within(0.001).of(300.0)
    expect(ten_years.annualized).to be_within(0.05).of(14.87)
  end

  it "leaves the cell of a series younger than the period empty" do
    row = described_class.call(symbols: ["^TEST", "YNG"], years: [10]).rows.first

    expect(row.cells["YNG"]).to be_nil
  end

  it "returns nil for unknown symbols" do
    expect(described_class.call(symbols: ["NOPE"], years: [1])).to be_nil
  end

  context "with a hole in the history at the start of the period" do
    before { Assets::Value.where(asset: index, date: as_of.years_ago(1)).delete_all }

    it "refuses a start price older than the period" do
      expect(described_class.call(symbols: ["^TEST"], years: [1]).rows.first.cells["^TEST"]).to be_nil
    end
  end
end
