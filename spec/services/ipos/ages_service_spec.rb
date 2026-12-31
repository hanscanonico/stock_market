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
    expect(listing.growth).to match([1.0, be_within(1e-6).of(1.1), be_within(1e-6).of(52.25 / 49.5),
                                     be_within(1e-6).of(53 / 49.5)])
    expect(listing).to have_attributes(first_day: Date.new(2026, 6, 3), age: 3, last_date: Date.new(2026, 6, 8),
                                       last_growth: be_within(1e-6).of(53 / 49.5),
                                       lowest: be_within(1e-6).of(52.25 / 49.5))
  end

  it "sets the index beside it over the same days, at its last close before a day it lacks" do
    seed_sessions("NEW", "2026-06-03", [10, 9, 12, 13, 14])

    expect(listing.index_growth).to eq([1.0, 520 / 510.0, 530 / 510.0, 530 / 510.0, 530 / 510.0].map { it.round(6) })
    expect(listing).to have_attributes(last_index_growth: 530 / 510.0, lowest: 0.9)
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

  it "keeps five years of sessions, and counts the rest in the age" do
    stub_const("#{described_class}::LONGEST", 2)
    seed_sessions("NEW", "2026-06-03", [10, 11, 12, 13])

    expect(listing).to have_attributes(growth: [1.0, 1.1, 1.2], age: 3, last_growth: 1.3, followed?: false)
  end

  it "stops following a stock on the day it is five years old" do
    stub_const("#{described_class}::LONGEST", 2)
    seed_sessions("NEW", "2026-06-03", [10, 11, 12])

    expect(listing).to have_attributes(age: 2, followed?: false)
  end
end
