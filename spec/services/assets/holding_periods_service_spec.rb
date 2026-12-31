# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::HoldingPeriodsService do
  include ActiveSupport::Testing::TimeHelpers

  let(:asset) { create(:index, symbol: "^TEST") }

  def closes(bars) = seed_asset_values(asset, bars.keys) { |date, _i| { open: bars[date], close: bars[date] } }
  def result(years: [1], earlier: {}) = described_class.call(symbol: "^TEST", years: years, earlier: earlier)

  it "measures from the last close of a month to the last close of the same month, years later", :aggregate_failures do
    closes(Date.new(2002, 12, 2) => 500.0, Date.new(2002, 12, 31) => 100.0, Date.new(2004, 12, 30) => 121.0, Date.new(2005, 1, 3) => 300.0)
    row = result(years: [2]).rows.first

    expect([row.worst.from, row.worst.to]).to eq([Date.new(2002, 12), Date.new(2004, 12)])
    expect(row.worst.yearly).to be_within(0.001).of(10)
  end

  it "ranks every period and counts the ones that lost", :aggregate_failures do
    first_year = [100.0, 100.0, 100.0, 100.0].each_with_index.to_h { |close, i| [Date.new(2003, i + 1, 28), close] }
    closes(first_year.merge([90.0, 100.0, 120.0, 150.0, 10.0].each_with_index.to_h { |close, i| [Date.new(2004, i + 1, 28), close] }))
    row = result.rows.first

    expect([row.total, row.losses, row.loss_share]).to eq([4, 1, 25.0])
    expect([row.worst.yearly, row.median, row.best.yearly].map { |change| change.round(1) }).to eq([-10.0, 10.0, 50.0])
  end

  it "leaves out the newest month and the lengths no period covers", :aggregate_failures do
    closes(Date.new(2003, 12, 31) => 100.0, Date.new(2004, 1, 30) => 100.0, Date.new(2004, 12, 31) => 110.0, Date.new(2005, 1, 19) => 50.0)

    expect(result(years: [1, 5]).rows.map { |row| [row.years, row.total] }).to eq([[1, 1]])
    expect(result.last_month).to eq(Date.new(2004, 12))
  end

  it "stops at the last whole month once the prices stop coming" do
    closes(Date.new(2003, 11, 28) => 100.0, Date.new(2004, 11, 30) => 110.0, Date.new(2004, 12, 10) => 50.0)

    travel_to(Time.zone.local(2006, 6, 1)) { expect(result.last_month).to eq(Date.new(2004, 11)) }
  end

  it "has no result without an asset or without a full period", :aggregate_failures do
    expect(result).to be_nil
    closes(Date.new(2004, 12, 31) => 110.0)
    expect(result).to be_nil
  end

  context "with older closes from another source" do
    let(:earlier) { { Date.new(2002, 12) => 1000.0, Date.new(2003, 12) => 1100.0 } }

    it "carries them on with the asset's own changes", :aggregate_failures do
      closes(Date.new(2002, 12, 31) => 7.0, Date.new(2003, 12, 31) => 50.0, Date.new(2004, 12, 31) => 40.0, Date.new(2005, 1, 3) => 1.0)
      row = result(earlier: earlier).rows.first

      expect([row.worst.yearly, row.best.yearly].map { |change| change.round(1) }).to eq([-20.0, 10.0])
      expect(result(years: [2], earlier: earlier).rows.first.worst.yearly.round(2)).to eq(-6.19)
    end

    it "stops where they stop without the asset or its close in the month that joins them", :aggregate_failures do
      expect(result(earlier: earlier).last_month).to eq(Date.new(2003, 12))
      closes(Date.new(2003, 11, 28) => 50.0, Date.new(2004, 12, 31) => 40.0, Date.new(2005, 1, 3) => 40.0)
      expect(result(earlier: earlier).last_month).to eq(Date.new(2003, 12))
    end
  end

  context "after inflation" do
    def real(years: [1]) = described_class.call(symbol: "^TEST", years: years, after_inflation: true)

    before do
      closes(Date.new(2024, 9, 30) => 100.0, Date.new(2024, 10, 31) => 100.0, Date.new(2025, 9, 30) => 103.0,
             Date.new(2025, 10, 31) => 105.0, Date.new(2025, 11, 28) => 106.0, Date.new(2025, 12, 31) => 107.0)
    end

    it "divides each month-end close by the consumer prices of its month", :aggregate_failures do
      store_us_prices(Date.new(2024, 9), [100.0, 100.0, *Array.new(10, 101.0), 105.0, nil, 103.0])
      row = real.rows.first

      expect([row.total, row.losses]).to eq([2, 1])
      expect([row.worst.from, row.worst.yearly.round(3)]).to eq([Date.new(2024, 9), -1.905])
      expect([row.best.from, row.best.yearly.round(3)]).to eq([Date.new(2024, 10), 0.0])
    end

    it "ends with the last month of consumer prices, while the closes go on", :aggregate_failures do
      store_us_prices(Date.new(2024, 9), [100.0, 100.0, *Array.new(10, 101.0), 105.0])

      expect(real.last_month).to eq(Date.new(2025, 9))
      expect(result.last_month).to eq(Date.new(2025, 12))
    end

    it "leaves the figures as quoted alone" do
      as_quoted = result.rows
      store_us_prices(Date.new(2024, 9), Array.new(15, 50.0))

      expect(result.rows).to eq(as_quoted)
    end

    it "has none without consumer prices in the currency of the asset", :aggregate_failures do
      expect(real).to be_nil
      store_us_prices(Date.new(2024, 9), Array.new(15, 100.0))
      asset.update!(currency: "EUR")

      expect(real).to be_nil
    end
  end
end
