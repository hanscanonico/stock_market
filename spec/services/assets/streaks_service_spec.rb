# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::StreaksService do
  def seed(closes)
    seed_asset_values(create(:index, symbol: "^GSPC"), closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  # One close per weekday, from Thursday January 1, 2026.
  def seed_days(*closes) = seed((Date.new(2026, 1, 1)..).lazy.select(&:on_weekday?).first(closes.size).zip(closes).to_h)
  def seed_months(*closes) = seed(closes.each_with_index.to_h { |close, i| [(Date.new(2025, 1, 1) >> i).end_of_month, close] })

  def unit(name, from: nil) = described_class.call(symbol: "^GSPC", from: from).units.fetch(name)
  def summary(streak) = streak && [streak.direction, streak.length, streak.last_date.iso8601, streak.change.round(1)]
  def summaries(streaks) = streaks.map { |streak| summary(streak) }

  it "ranks runs by length, the latest first among equals, with their total change", :aggregate_failures do
    seed_days(100, 110, 121, 100, 90, 95, 96, 97, 50, 60, 66)

    expect(summaries(unit(:day).rises)).to eq([[1, 3, "2026-01-12", 7.8], [1, 2, "2026-01-15", 32.0], [1, 2, "2026-01-05", 21.0]])
    expect(summaries(unit(:day).falls)).to eq([[-1, 2, "2026-01-07", -25.6], [-1, 1, "2026-01-13", -48.5]])
  end

  it "gives the run in progress and the last one at least as long", :aggregate_failures do
    seed_days(100, 110, 121, 130, 120, 121, 122, 110, 105, 111, 112)

    expect(summary(unit(:day).current)).to eq([1, 2, "2026-01-15", 6.7])
    expect(summary(unit(:day).before(unit(:day).current))).to eq([1, 2, "2026-01-09", 1.7])
  end

  it "finds the last one as long as the run would be a day later", :aggregate_failures do
    seed_days(100, 110, 121, 130, 120, 121, 122, 110, 105, 111, 112)
    current = unit(:day).current

    expect(summary(unit(:day).before(current.with(length: 3)))).to eq([1, 3, "2026-01-06", 30.0])
    expect(unit(:day).before(current.with(length: 4))).to be_nil
    expect(summary(unit(:day).before(current.with(direction: -1, length: 1)))).to eq([-1, 2, "2026-01-13", -13.9])
  end

  it "has no earlier run to give for the longest of the history", :aggregate_failures do
    seed_days(100, 110, 100, 99, 98)

    expect(summary(unit(:day).current)).to eq([-1, 3, "2026-01-07", -10.9])
    expect(unit(:day).before(unit(:day).current)).to be_nil
  end

  it "counts a run in the year that it ended in, and gives 0 to a year without one" do
    seed({ "2024-12-27" => 100, "2024-12-30" => 110, "2024-12-31" => 90, "2025-01-02" => 80, "2025-01-03" => 70 }
           .transform_keys { |date| Date.iso8601(date) })

    expect(described_class.call(symbol: "^GSPC").years).to eq(2024 => [1, 0], 2025 => [0, 3])
  end

  it "ends a run at an unchanged close", :aggregate_failures do
    seed_days(100, 110, 110, 120, 120, 120)

    expect(summaries(unit(:day).rises)).to eq([[1, 1, "2026-01-06", 9.1], [1, 1, "2026-01-02", 10.0]])
    expect(unit(:day).falls).to be_empty
    expect(unit(:day).current).to be_nil
  end

  it "counts a month from its last session on, a Friday here", :aggregate_failures do
    seed_months(100, 110, 120, 90)
    expect(summaries(unit(:month).rises)).to eq([[1, 2, "2025-03-31", 20.0]])
    expect(summary(unit(:month).current)).to eq([-1, 1, "2025-04-30", -25.0])

    asset = Asset.find_by!(symbol: "^GSPC")
    [Date.new(2025, 5, 29), Date.new(2025, 5, 30)].zip(%w[2025-04-30 2025-05-30]).each do |day, last_month_end|
      seed_asset_values(asset, [day]) { { open: 45, close: 45 } }
      expect(unit(:month).current.last_date.iso8601).to eq(last_month_end)
    end
  end

  it "counts a week cut short by a holiday from its last session on" do
    seed([18, 21, 22, 23, 24].zip([100, 101, 102, 103, 110]).to_h { |day, close| [Date.new(2026, 12, day), close] })

    expect(summary(unit(:week).current)).to eq([1, 1, "2026-12-24", 10.0])
  end

  it "counts a week from one last close to the next" do
    seed_days(100, 90, 95, 80, 85, 99, 91, 70, 100, 95, 70, 92, 60)

    expect(summaries(unit(:week).rises)).to eq([[1, 2, "2026-01-16", 2.2]])
  end

  it "keeps the ten longest" do
    seed_days(*(1..26).flat_map { |i| [i.odd? ? 100 : 110] })

    expect(unit(:day).rises.size).to eq(10)
  end

  it "starts where it is told to and after the last hole in the history", :aggregate_failures do
    seed({ "2025-10-01" => 1, "2025-10-02" => 2, "2026-01-01" => 100, "2026-01-02" => 110, "2026-01-05" => 120 }.transform_keys { |date| Date.iso8601(date) })

    expect(summary(unit(:day).current)).to eq([1, 2, "2026-01-05", 20.0])
    expect(summary(unit(:day, from: Date.new(2026, 1, 2)).current)).to eq([1, 1, "2026-01-05", 9.1])
  end

  it "has no answer without two closes", :aggregate_failures do
    seed_days(100)

    expect(described_class.call(symbol: "^GSPC")).to be_nil
    expect(described_class.call(symbol: "^FCHI")).to be_nil
  end
end
