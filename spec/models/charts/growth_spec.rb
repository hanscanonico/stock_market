# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Growth do
  def chart(rows) = described_class.new(rows.map { |day, amounts| [Date.parse(day.to_s), amounts] })
  def levels(*amounts) = chart({ "2020-01-01": [100, 100], "2026-01-01": amounts }).levels

  it "gives the same height to the same growth, whatever the amount" do
    lines = chart({ "2020-01-01": [100, 100], "2020-01-11": [1_000, 100], "2020-01-21": [10_000, 1_000] }).lines

    expect(lines).to eq(["M0.0,100.0 50.0,50.0 100.0,0.0", "M0.0,100.0 50.0,100.0 100.0,50.0"])
  end

  it "writes six round amounts at most", :aggregate_failures do
    expect(levels(3_180, 45).map(&:value)).to eq([50, 100, 200, 500, 1_000, 2_000])
    expect(levels(5_000, 45).map(&:value)).to eq([100, 300, 1_000, 3_000])
    expect(levels(3_838_010, 54_671).map(&:value)).to eq([100, 1_000, 10_000, 100_000, 1_000_000])
  end

  it "takes closer ones where the lines cover little, in whole amounts", :aggregate_failures do
    expect(levels(310, 98).map(&:value)).to eq([100, 150, 200, 300])
    expect(chart({ "2020-01-01": [2, 2], "2026-01-01": [1.4, 9] }).levels.map(&:value)).to eq([2, 3, 5, 7])
  end

  it "keeps the usual ones where there are three of them" do
    expect(levels(700, 100).map(&:value)).to eq([100, 200, 500])
  end

  it "takes the most it can under three, and the powers of ten over six", :aggregate_failures do
    expect(chart({ "2020-01-01": [150, 150], "2026-01-01": [230, 140] }).levels.map(&:value)).to eq([150, 200])
    expect(levels(1_000_000_000, 100).map(&:value)).to eq((2..9).map { |power| 10**power })
  end

  it "marks the line of the first sum", :aggregate_failures do
    expect(levels(400, 25).map { |level| [level.value, level.height, level.marked] })
      .to eq([[50, 75.0, false], [100, 50.0, true], [200, 25.0, false]])
    expect(levels(104, 97).map { |level| [level.value, level.marked] }).to eq([[100, true]])
  end

  it "keeps the first row and one in three of a long history to read, up to the last one", :aggregate_failures do
    months = (0...401).to_h { |i| [Date.new(1993, 1, 1) >> i, [100 + i, 100]] }
    readings = described_class.new(months.to_a).readings

    expect(readings.size).to eq(135)
    expect(readings.first).to have_attributes(date: Date.new(1993, 1, 1), amounts: [100, 100], across: 0.0)
    expect(readings.last(2)).to match([have_attributes(date: Date.new(2026, 2, 1), amounts: [497, 100]),
                                       have_attributes(date: Date.new(2026, 5, 1), amounts: [500, 100], across: 100.0)])
  end
end
