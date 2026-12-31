# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::YearlyRunsService do
  let(:today) { Date.new(2026, 12, 23) }
  let(:result) { described_class.call(session: Assets::UsSession.new) }

  def year_end(year) = Date.new(year + 1).prev_weekday

  # The last close is the one of today, the others those of each year's end up to 2025.
  def stock(symbol, *closes, on: today, **attributes)
    create(:stock, symbol: symbol, name: symbol, currency: "USD", **attributes).tap do |asset|
      *year_ends, last = closes
      dates = year_ends.each_index.map { |age| year_end(2026 - year_ends.size + age) }
      seed_asset_values(asset, [*dates, on]) { |_date, i| { close: [*year_ends, last][i] } }
      asset.refresh_price_cache!
    end
  end

  def runs = result.rows.to_h { |row| [row.symbol, row.years] }

  it "counts the rising years back from the last finished one, the longest runs first", :aggregate_failures do
    stock("THREE", 100, 90, 99, 100, 150, 120)
    stock("FOUR", 100, 110, 120, 121.2, 140, 154)
    stock("NONE", 100, 110, 120, 130, 125, 200)

    expect(result).to have_attributes(last_year: 2025, date: today)
    expect(runs).to eq("FOUR" => 4, "THREE" => 3)
    expect(result.rows.first).to have_attributes(since: 2022, weakest_year: 2024, weakest: be_within(0.001).of(1), so_far: be_within(0.001).of(10), price: 154.0)
    expect(result.rows.last).to have_attributes(since: 2023, weakest_year: 2024, so_far: be_within(0.001).of(-20))
  end

  it "ends a run at a flat year, at a missing close, at a close of zero and at the year of the listing" do
    stock("FLAT", 100, 110, 110, 120, 130, 140)
    stock("ZERO", 100, 110, 0, 120, 130, 140)
    listed = stock("LISTED", 100, 110, 120)
    seed_asset_values(listed, [Date.new(2024, 3, 1)]) { { close: 50 } }
    missing = stock("MISSING", 100, 110, 120, 130, 140, 150)
    missing.asset_values.where(date: year_end(2023)).delete_all

    expect(runs).to eq("FLAT" => 2, "LISTED" => 1, "MISSING" => 1, "ZERO" => 1)
  end

  it "reads the close of the last weekday of a year that ends on a weekend" do
    expect([year_end(2022), year_end(2023)]).to eq([Date.new(2022, 12, 30), Date.new(2023, 12, 29)])
    stock("OK", 100, 110, 120, 130, 140)

    expect(result.rows.sole.since).to eq(2023)
  end

  it "leaves out the stocks under a dollar and those that no longer trade" do
    stock("GOOD", 1, 2, 3)
    stock("PENNY", 0.1, 0.2, 0.9)
    stock("ALSO", 1, 2, 3)
    stock("GONE", 1, 2, 3, on: Date.new(2026, 11, 2))

    expect(runs.keys).to contain_exactly("GOOD", "ALSO")
  end

  it "counts each span among the stocks listed for all of it" do
    stock("FIVE", 1, 2, 3, 4, 5, 6, 7)
    stock("FOUR", 1, 2, 3, 4, 5, 6)
    stock("FELL", 9, 8, 7, 8, 9, 10, 11)

    expect(result.spans.map { |span| [span.years, span.risen, span.compared] })
      .to eq([[3, 3, 3], [5, 1, 2], [7, 0, 0], [10, 0, 0], [15, 0, 0]])
    expect(result.spans.second.share).to eq(50)
  end

  it "compares the year after a run of five with every year", :aggregate_failures do
    stock("WENT_ON", 1, 2, 3, 4, 5, 6, 7, 8)
    stock("FELL", 1, 2, 3, 4, 5, 6, 5, 8)

    expect(result.sequel).to have_attributes(first_year: 2006, after_a_run: 50.0, usual: be_within(0.001).of(1100.0 / 12))
  end

  it "has no change for this year from the last close of a year to the first one of the next", :aggregate_failures do
    stock("DONE", 100, 110, 120, on: year_end(2026))

    expect(result.last_year).to eq(2026)
    expect(result.rows.sole).to have_attributes(years: 2, since: 2025, so_far: nil)
  end

  it "takes every stock of a group at the newest session they have all closed", :aggregate_failures do
    late = stock("LATE", 100, 110, 121, on: Date.new(2026, 12, 30))
    ahead = stock("AHEAD", 100, 110, 200, on: Date.new(2027, 1, 4))
    seed_asset_values(ahead, [Date.new(2026, 12, 30)]) { { close: 132 } }
    result = described_class.call(session: Assets::GroupSession.new([late, ahead].map(&:symbol)))

    expect(result).to have_attributes(last_year: 2025, date: Date.new(2026, 12, 30))
    expect(result.rows.map { |row| [row.symbol, row.price, row.so_far.round(6)] })
      .to eq([["AHEAD", 132.0, 20.0], ["LATE", 121.0, 10.0]])
  end

  it "is nil without prices" do
    expect(result).to be_nil
  end
end
