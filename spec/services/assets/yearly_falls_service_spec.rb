# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::YearlyFallsService do
  def seed(closes)
    closes = closes.transform_keys { |date| Date.iso8601(date) }
    seed_asset_values(create(:index, symbol: "^GSPC"), closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  def call(from: nil) = described_class.call(symbol: "^GSPC", from: from)
  def year(number) = call.years.fetch(number)
  def day(date) = Date.iso8601(date)

  it "takes the deepest fall from a high to a later low, not the gap between the year's extremes" do
    seed("2025-12-31" => 100, "2026-01-05" => 80, "2026-01-06" => 120, "2026-01-07" => 90, "2026-01-08" => 130, "2026-01-09" => 110)

    # The low of the year, 80, comes before its high, 130.
    expect(year(2026)).to have_attributes(fall: -25, from: day("2026-01-06"), to: day("2026-01-07"), change: 10)
  end

  it "starts each year from the last close of the year before, and cuts a fall at the turn of the year", :aggregate_failures do
    seed("2025-12-01" => 100, "2025-12-15" => 200, "2025-12-31" => 160, "2026-01-05" => 120, "2026-01-06" => 144)

    expect(year(2025)).to have_attributes(fall: -20, from: day("2025-12-15"), to: day("2025-12-31"), change: 60)
    expect(year(2026)).to have_attributes(fall: -25, from: day("2025-12-31"), to: day("2026-01-05"), change: -10)
  end

  it "reads an exact 10% as 10%" do
    seed("2025-12-31" => 0.9, "2026-01-05" => 0.81)

    expect(year(2026).fall).to eq(-10)
  end

  it "has no fall in a year that only rose" do
    seed("2025-12-31" => 100, "2026-01-05" => 101, "2026-01-06" => 105)

    expect(year(2026)).to have_attributes(fall: 0, change: 5)
  end

  it "starts where it is told to, and after the last hole in the history", :aggregate_failures do
    seed("2025-10-01" => 500, "2026-01-05" => 100, "2026-01-06" => 90, "2026-01-07" => 81)

    expect(year(2026)).to have_attributes(fall: -19, from: day("2026-01-05"))
    expect(call(from: day("2026-01-06")).years.fetch(2026)).to have_attributes(fall: -10, from: day("2026-01-06"))
  end

  it "has no answer without two closes", :aggregate_failures do
    expect(call).to be_nil
    seed("2026-01-05" => 100)

    expect(call).to be_nil
  end
end
