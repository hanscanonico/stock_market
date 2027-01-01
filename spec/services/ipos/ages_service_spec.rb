# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ipos::AgesService do
  before do
    stub_ipo_list({ "NEW" => { first_day: "2026-06-03", offer: "40" }, "LATE" => { first_day: "2026-06-02" } })
    seed_sessions("SPY", "2026-06-01", [500, 500, 510, 520, 530], factory: :etf)
  end

  def listing(symbol = "NEW") = described_class.call.find { it.symbol == symbol }

  # Real closes of 100, 110, then 104.5 once a 1.10 dividend goes, then a 2-for-1 split: stored as the source rescales them.
  it "shows the first close at the price of its day, undoing the later dividend and split", :aggregate_failures do
    seed_sessions("NEW", "2026-06-02", [40, 49.5, 54.45, { close: 52.25, dividends: 0.55 }, { close: 53, stock_splits: 2 }])

    expect(listing.first_close).to eq(100.0)
    expect(listing.line).to match([1.0, be_within(1e-6).of(1.1), be_within(1e-6).of(52.25 / 49.5), be_within(1e-6).of(53 / 49.5)])
    expect(listing).to have_attributes(first_day: Date.new(2026, 6, 3), age: 3, last_date: Date.new(2026, 6, 8),
                                       last_growth: be_within(1e-9).of(53 / 49.5), lowest: be_within(1e-9).of(52.25 / 49.5))
  end

  it "sets the index beside it over the same days, at its last close before a day it lacks" do
    seed_sessions("NEW", "2026-06-03", [10, 9, 12, 13, 14])

    expect(listing).to have_attributes(last_index_growth: 530 / 510.0, lowest: 0.9, index_points: {})
  end

  it "leaves out a stock whose stored history doesn't start on its first day" do
    seed_sessions("LATE", "2026-06-03", [10, 11])

    expect(listing("LATE")).to be_nil
  end

  it "leaves out a stock listed before the index has a close" do
    stub_ipo_list({ "NEW" => { first_day: "2026-05-29", offer: "40" } })
    seed_sessions("NEW", "2026-05-29", [10, 11, 12])

    expect(listing).to be_nil
  end

  context "with more than five years of sessions" do
    before do
      stub_ipo_list({ "NEW" => { first_day: "2026-06-03", offer: "40" } })
      seed_sessions("SPY", "2026-06-08", Array.new(1_300) { 530 + it })
      bars = Array.new(1_265) { |i| { close: 10 + (i * 0.01), dividends: (0.5 if i == 1_263) } }
      seed_sessions("NEW", "2026-06-03", bars)
    end

    it "keeps five years of sessions and the index at each period, and counts the rest in the age", :aggregate_failures do
      expect(listing.line.size).to eq(1_261)
      expect(listing).to have_attributes(age: 1_264, last_growth: be_within(1e-9).of(22.64 / 10))
      expect([listing.at(1_260), listing.at(1_261)]).to match([be_within(1e-5).of(22.6 / 10), nil])
      expect(listing.index_points.keys).to eq(described_class::POINTS)
      expect(listing.index_at(21)).to eq((530 + 18) / 510.0)
    end

    it "undoes a dividend paid after the five years" do
      expect(listing.first_close).to eq((10 * (1 + (0.5 / 22.62))).round(2))
    end
  end
end
