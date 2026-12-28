# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::BelowHigh do
  def chart(falls, threshold: -20)
    described_class.new(falls.map { |day, fall| [Date.parse(day.to_s), fall] }, threshold: threshold)
  end

  def monthly(from, to) = (from..to).flat_map { |year| (1..12).map { |month| ["#{year}-#{month}-15", -1.0] } }

  it "draws the edge of the falls, and the area between it and 0%", :aggregate_failures do
    drawn = chart({ "2020-01-01": -10.0, "2020-01-11": 0.0, "2020-01-21": -40.0 })

    expect(drawn.edge).to eq("M0.0,25.0 50.0,0.0 100.0,100.0")
    expect(drawn.area).to eq("M0.0,25.0 50.0,0.0 100.0,100.0V0H0Z")
  end

  it "marks the threshold among the round values of its scale", :aggregate_failures do
    deep = chart({ "2020-01-01": 0.0, "2020-02-01": -60.0 }, threshold: -30).levels
    shallow = chart({ "2020-01-01": 0.0, "2020-02-01": -5.0 }, threshold: -10).levels

    expect(deep.map(&:value)).to contain_exactly(0, -20, -30, -40, -60)
    expect(deep.select(&:marked).map { |level| [level.value, level.height] }).to eq([[-30, 50.0]])
    expect(shallow.select(&:marked).map { |level| [level.value, level.height] }).to eq([[-10, 100.0]])
  end

  it "keeps the deepest point of every few months to read, and the latest", :aggregate_failures do
    long = chart(monthly(1927, 2026).each_with_index.map { |(day, _), i| [day, i == 500 ? -80.0 : -1.0] })

    expect(long.readings.size).to eq(201)
    expect(long.readings).to include(long.deepest)
    expect(long.readings.last.date).to eq(Date.new(2026, 12, 15))
    expect(chart(monthly(2020, 2021)).readings.size).to eq(24)
    expect(chart({ "2020-01-01": -10.0 }).readings.map(&:fall)).to eq([-10.0])
  end

  it "thins out for a small picture, with its deepest point and its scale", :aggregate_failures do
    long = chart(monthly(1927, 2026).each_with_index.map { |(day, _), i| [day, i == 500 ? -80.0 : -1.0] })

    expect(long.thinned.points.size).to eq(201)
    expect(long.thinned.deepest.date).to eq(long.deepest.date)
    expect(long.thinned.levels).to eq(long.levels)
  end

  it "names the years from its first month to its last" do
    expect(chart(monthly(2023, 2026)).years.map(&:first)).to eq([2024, 2025, 2026])
  end
end
