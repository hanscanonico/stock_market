# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::YearlyReturns do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to Time.zone.local(2026, 6, 16, 12) }

  let(:stock) { create(:stock, symbol: "KO") }

  def store(asset, *closes)
    days = [2022, 2023, 2024, 2025].map { |year| Date.new(year, 12, 30) } << Date.new(2026, 6, 15)
    seed_asset_values(asset, days.last(closes.size)) { |_, i| { close: closes[i] } }
  end

  def years(asset, current: true) = described_class.for(asset, current: current)&.rows&.map(&:year)

  it "has every full year, then the one under way" do
    store(stock, 10, 12, 9, 18, 20)

    expect(years(stock)).to eq([2023, 2024, 2025, 2026])
  end

  it "stops at the last full year of an asset that is no longer quoted" do
    store(stock, 10, 12, 9, 18, 20)

    expect(years(stock, current: false)).to eq([2023, 2024, 2025])
  end

  it "waits for three full years" do
    store(stock, 12, 9, 18, 20)

    expect(years(stock)).to be_nil
  end

  it "leaves out a price that fell to zero" do
    store(stock, 10, 12, 0, 18, 20)

    expect(years(stock)).to be_nil
  end

  it "counts the dividends of a stock, which its closes hold, and none of an index", :aggregate_failures do
    index = create(:index, symbol: "^GSPC")
    [stock, index].each { |asset| store(asset, 10, 12, 9, 18, 20) }

    expect(described_class.for(stock, current: true)).to be_dividends
    expect(described_class.for(index, current: true)).not_to be_dividends
  end

  it "leaves out what nobody holds for its return", :aggregate_failures do
    [create(:interest_rate, symbol: "^TNX"), create(:index, symbol: "^VIX"), create(:foreign_exchange, symbol: "EURUSD=X")].each do |asset|
      store(asset, 10, 12, 9, 18, 20)
      expect(years(asset)).to be_nil
    end
  end
end
