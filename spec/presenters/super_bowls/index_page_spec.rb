# frozen_string_literal: true

require "rails_helper"

RSpec.describe SuperBowls::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  subject(:page) { described_class.build }

  # The last close of each year, one point above the one before.
  def seed_year_ends(years)
    dates = years.map { |year| Date.new(year, 12, 30) }
    seed_asset_values(create(:index, symbol: "^GSPC"), dates) { |_date, i| { close: 100 + i } }
  end

  before { travel_to(Date.new(2027, 1, 4)) }

  it "sets the rule beside a rise expected every year", :aggregate_failures do
    seed_year_ends(1966..2026)

    expect(page.record).to have_attributes(total: 60, rises: 60, right: 31, right_at_first: 39)
    expect(page.by_winner.transform_values(&:total)).to eq(nfc: 31, afc: 29, all: 60)
  end

  it "counts the last twenty full years apart once there are more" do
    seed_year_ends(1966..2026)

    # NFC teams won 9 games from 2008 to 2025, and the one of 2026.
    expect(page.recent).to have_attributes(total: 20, rises: 20, right: 10)
  end

  it "has no separate count of twenty years or fewer" do
    seed_year_ends(2006..2026)

    expect(page).to have_attributes(record: have_attributes(total: 20), recent: nil)
  end

  it "never counts a flat year as a rise" do
    seed_asset_values(create(:index, symbol: "^GSPC"), (2023..2026).map { |year| Date.new(year, 12, 30) }) { { close: 100 } }

    # The team of 2024 came from the AFC, so the rule called for a fall.
    expect(page.record).to have_attributes(total: 3, rises: 0, right: 1)
  end

  it "leaves a year without its December close out of the counts" do
    seed_year_ends([*2010..2014, *2016..2026])

    expect(page.years.select(&:full?).map(&:year)).to eq([*2017..2026, *2011..2014].sort.reverse)
  end

  it "announces the next game up to its day", :aggregate_failures do
    travel_to(Date.new(2027, 2, 14))
    expect(page.next_game).to eq(Date.new(2027, 2, 14))

    travel_to(Date.new(2027, 2, 15))
    expect(page.next_game).to be_nil
  end
end
