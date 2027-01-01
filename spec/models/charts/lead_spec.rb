# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Lead do
  let(:month_ends) { (0..240).map { |month| Date.new(2006, 1, 31) >> month } }
  let(:rows) { month_ends.each_with_index.map { |day, index| [day, 100 - (index / 4.0)] } }
  let(:chart) { described_class.new(rows, marked_on: Date.new(2014, 11, 30)) }

  it "draws each point across the years, with the mark on the day the text came out", :aggregate_failures do
    expect([chart.points.first.across, chart.points.last.across]).to eq([0, 100])
    expect(chart.mark_across).to be_between(40, 50)
    expect(chart.marked_point.date).to eq(Date.new(2014, 11, 30))
    expect(chart.line).to start_with("M0.0,0.0 ").and(end_with(" 100.0,100.0"))
  end

  it "always draws the level where the two lines stand even, and marks it", :aggregate_failures do
    levels = chart.levels

    expect(levels.find(&:marked).value).to eq(100)
    expect(levels.map(&:value)).to include(40)
    expect(levels.size).to be <= described_class::MOST_STEPS + 2
  end

  it "reads out at most a point every few months, with the marked day and the last", :aggregate_failures do
    readings = chart.readings

    expect(readings.size).to be <= described_class::MOST_READINGS + 2
    expect(readings.map(&:date)).to include(Date.new(2014, 11, 30), month_ends.last)
    expect(readings.map(&:date)).to eq(readings.map(&:date).sort)
  end

  it "has no mark for a strategy whose funds came after its text", :aggregate_failures do
    late = described_class.new(rows)

    expect([late.mark_across, late.marked_point]).to eq([nil, nil])
    expect(late.readings.last.date).to eq(month_ends.last)
  end
end
