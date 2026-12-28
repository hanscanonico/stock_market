# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Highlights do
  def cell(key, value) = { key: key, value: value, from: Date.new(2016, 12, 28), available: !value.nil? }

  def growth(*cells, category: :stock, **)
    described_class.new(asset: build_stubbed(category, **), returns: cells, tests: nil).growth
  end

  it "counts from the longest of the periods that the asset has", :aggregate_failures do
    expect(growth(cell("1y", 26.17), cell("5y", 96.44), cell("10y", 1181.61)))
      .to have_attributes(years: 10, from: Date.new(2016, 12, 28), worth: 128_000)
    expect(growth(cell("1y", 26.17), cell("5y", 96.44), cell("10y", nil))).to have_attributes(years: 5, worth: 19_600)
    expect(growth(cell("ytd", 12.0), cell("1y", -90.123))).to have_attributes(years: 1, worth: 988)
  end

  it "keeps whole amounts where little is left", :aggregate_failures do
    expect(growth(cell("3y", -99.876))).to have_attributes(years: 3, worth: 12)
    expect(growth(cell("3y", -100.0)).worth).to eq(0)
  end

  it "has none for an asset younger than a year, nor for one that nobody invests in", :aggregate_failures do
    expect(growth(cell("6m", 26.17), cell("1y", nil))).to be_nil
    expect(described_class.new(asset: build_stubbed(:stock), returns: nil, tests: nil).growth).to be_nil
    expect(growth(cell("10y", 12.0), category: :foreign_exchange)).to be_nil
    expect(growth(cell("10y", 12.0), category: :interest_rate)).to be_nil
    expect(growth(cell("10y", 12.0), category: :index, symbol: "^GSPC")).to be_present
    expect(growth(cell("10y", 12.0), category: :index, symbol: "^VIX")).to be_nil
  end
end
