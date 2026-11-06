# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::SnapshotService do
  include ActiveSupport::Testing::TimeHelpers

  let(:yield10) { create(:index, symbol: "^TNX", name: "US 10 Year Treasury") }
  let(:closes) do
    { Date.new(2025, 8, 1) => 3.5, Date.new(2025, 10, 20) => 3.9, Date.new(2025, 10, 24) => 4.0,
      Date.new(2026, 5, 4) => 5.3, Date.new(2026, 10, 23) => 4.99 }
  end

  around { |example| travel_to(Date.new(2026, 10, 26)) { example.run } }

  before { seed_asset_values(yield10, closes.keys) { |date| { close: closes.fetch(date) } } }

  it "reports the latest close, the close a year earlier and the 52-week closing range" do
    row = described_class.call(symbols: ["^TNX"]).rows.first

    expect([row.date, row.close, row.year_ago, row.low, row.high]).to eq([Date.new(2026, 10, 23), 4.99, 3.9, 4.0, 5.3])
  end

  it "dates the snapshot by its newest close" do
    expect(described_class.call(symbols: ["^TNX"]).as_of).to eq(Date.new(2026, 10, 23))
  end

  it "returns nil for unknown symbols" do
    expect(described_class.call(symbols: ["NOPE"])).to be_nil
  end

  context "with a hole around the year-ago date" do
    before { Assets::Value.where(asset: yield10, date: Date.new(2025, 10, 20)).delete_all }

    it "leaves the year-ago close empty rather than reading a stale one" do
      expect(described_class.call(symbols: ["^TNX"]).rows.first.year_ago).to be_nil
    end
  end
end
