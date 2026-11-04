# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::DrawdownsService do
  include ActiveSupport::Testing::TimeHelpers

  let(:index) { create(:index, symbol: "^TEST", name: "Test Index") }
  let(:closes) do
    {
      Date.new(2020, 1, 2) => 100.0, Date.new(2020, 1, 3) => 120.0, Date.new(2020, 1, 6) => 90.0,
      Date.new(2020, 1, 7) => 60.0, Date.new(2020, 1, 8) => 125.0, Date.new(2020, 1, 9) => 115.0,
      Date.new(2020, 1, 10) => 100.0
    }
  end

  around { |example| travel_to(Date.new(2020, 1, 11)) { example.run } }

  before { seed_asset_values(index, closes.keys) { |date| { close: closes.fetch(date) } } }

  def episodes(threshold: 10)
    described_class.call(symbol: "^TEST", since: "2020-01-01", threshold: threshold).episodes
  end

  it "measures each decline from a record close to its lowest close" do
    first = episodes.first

    expect([first.peak_date, first.trough_date, first.depth.round(1)]).to eq([Date.new(2020, 1, 3), Date.new(2020, 1, 7), -50.0])
  end

  it "dates the recovery at the first close back at the old peak" do
    expect(episodes.first.recovery_date).to eq(Date.new(2020, 1, 8))
  end

  it "keeps a decline that has not recovered yet" do
    last = episodes.last

    expect([last.peak_date, last.recovered?, last.depth.round(1)]).to eq([Date.new(2020, 1, 8), false, -20.0])
  end

  it "keeps only declines at least as deep as the threshold" do
    expect(episodes(threshold: 30).size).to eq(1)
  end

  context "with a hole in the history" do
    let(:closes) do
      { Date.new(2019, 1, 2) => 100.0, Date.new(2019, 1, 3) => 120.0, Date.new(2019, 1, 4) => 80.0,
        Date.new(2019, 6, 3) => 50.0, Date.new(2019, 6, 4) => 40.0, Date.new(2019, 6, 5) => 60.0 }
    end

    it "never measures a decline across the hole or from the first bar after it" do
      expect(described_class.call(symbol: "^TEST", since: "2019-01-01", threshold: 10)).to be_nil
    end
  end

  context "without a decline as deep as the threshold" do
    it "returns nil so no empty table renders" do
      expect(described_class.call(symbol: "^TEST", since: "2020-01-01", threshold: 60)).to be_nil
    end
  end
end
