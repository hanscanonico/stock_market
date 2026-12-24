# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::RecordCloseService do
  let(:asset) { create(:index, symbol: "^GSPC") }

  def record = described_class.call(asset: asset)&.to_h

  it "gives the highest close and the first day it was reached" do
    closes = [100, 120, 110, 120, 90]
    seed_asset_values(asset, Array.new(5) { |i| Date.new(2026, 3, 2) + i }) { |_date, i| { close: closes[i], high: 500 } }

    expect(record).to eq(date: Date.new(2026, 3, 3), close: 120.0)
  end

  it "counts the last session of a year that the source lacks" do
    allow(OfficialYearEnds).to receive(:closes).with("^GSPC").and_return({ Date.new(2025, 12, 31) => 130.0 })
    seed_asset_values(asset, [Date.new(2025, 12, 30), Date.new(2026, 1, 2)]) { { close: 120 } }

    expect(record).to eq(date: Date.new(2025, 12, 31), close: 130.0)
  end

  it "has none without prices" do
    allow(OfficialYearEnds).to receive(:closes).and_return({})

    expect(record).to be_nil
  end
end
