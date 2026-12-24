# frozen_string_literal: true

require "rails_helper"

RSpec.describe Sectors::YearLeaders do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Date.new(2026, 12, 22)) }

  # One close at the end of each year from the one before +first+, moved by each change in percent.
  def seed(symbol, changes, first: 2023, type: :etf)
    closes = changes.reduce([100.0]) { |all, change| [*all, all.last * (1 + (change / 100.0))] }
    dates = Array.new(closes.size) { |i| [Date.new(first - 1 + i, 12, 31), Date.new(2026, 12, 21)].min }
    seed_asset_values(create(type, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
  end

  def index(*changes, **) = seed("^SP500TR", changes, type: :index, **)
  def history = described_class.new(symbols: %w[XLE XLK XLU XLC], benchmark: "^SP500TR")

  def table
    history.years.map do |year|
      [year.year, *[year.best, year.worst].flat_map { |sector| [sector.symbol, sector.change, sector.next_change] }, year.benchmark]
    end
  end

  it "names the best and worst sector of each finished year, with what each did the year after" do
    index(10, 20, 5, 9)
    seed("XLE", [30, -5, 6, 40])
    seed("XLK", [15, 25, 24, 16])
    seed("XLU", [-7, 12, 2, 4])

    expect(table).to eq([[2025, "XLK", 24.0, nil, "XLU", 2.0, nil, 5.0],
                         [2024, "XLK", 25.0, 24.0, "XLE", -5.0, 6.0, 20.0],
                         [2023, "XLE", 30.0, -5.0, "XLU", -7.0, 12.0, 10.0]])
  end

  it "counts how often each beat the index the year after, as shown, and how often the best came first again", :aggregate_failures do
    index(8, 10, 20, 5, 9, first: 2022)
    seed("XLE", [35, 30, -5, 5.04, 40], first: 2022)
    seed("XLK", [1, 9, 25, 24, 16], first: 2022)
    seed("XLU", [2, -7, 21, 2, 4], first: 2022)

    expect(history).to have_attributes(any?: true, best_ahead_after: 2, worst_ahead_after: 1, best_again: 2)
    expect(history.followed.map(&:year)).to eq([2024, 2023, 2022])
  end

  it "counts a sector from its fund's first full year", :aggregate_failures do
    index(10, 20, 5, 9)
    seed("XLE", [30, -5, 6, 40])
    seed("XLK", [15, 25, 24, 16])
    seed("XLC", [50, 3, 4], first: 2024)

    expect(table.map { |row| row.values_at(0, 1, 4) }).to eq([[2025, "XLK", "XLC"], [2024, "XLC", "XLE"], [2023, "XLE", "XLK"]])
  end

  it "waits for the last close of every sector before it adds a year", :aggregate_failures do
    travel_to(Date.new(2026, 1, 1))
    index(10, 20, 5)
    seed("XLE", [30, -5, 6])
    seed("XLK", [15, 25])

    expect(table.map(&:first)).to eq([2024, 2023])
    seed_asset_values(Asset.find_by!(symbol: "XLK"), [Date.new(2025, 12, 31)]) { { close: 200 } }
    expect(history.years.map(&:year)).to eq([2025, 2024, 2023])
  end

  it "has nothing to say without prices, nor with a single finished year", :aggregate_failures do
    expect(history).to have_attributes(any?: false, years: [])

    index(5, 9, first: 2025)
    seed("XLE", [6, 40], first: 2025)
    expect(history).to have_attributes(any?: false)
  end
end
