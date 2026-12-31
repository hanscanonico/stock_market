# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Sessions do
  let(:newer) { [0.0, 10.0, 20.0, 30.0, 40.0] }
  let(:older) { [0.0, 5.0, 10.0, 20.0, 50.0, 100.0, 60.0, 40.0, -20.0] }
  let(:chart) { described_class.new(newer, older) }

  it "draws both lines on one plain scale, across the sessions of the longer one", :aggregate_failures do
    expect(chart.newer_line).to eq("M0.0,83.3 12.5,75.0 25.0,66.7 37.5,58.3 50.0,50.0")
    expect(chart.older_line).to eq("M0.0,83.3 12.5,79.2 25.0,75.0 37.5,66.7 50.0,41.7")
  end

  it "draws the older line apart where it goes on after the newer one stops", :aggregate_failures do
    expect(chart.older_after).to start_with("M50.0,")
    expect(chart.older_after.split.size).to eq(5)
    expect(described_class.new(newer, older.first(5)).older_after).to be_nil
  end

  it "marks zero among round levels" do
    expect(chart.levels.map { [it.value, it.marked] }).to eq([[0, true], [50, false], [100, false]])
  end

  it "names round numbers of sessions under it" do
    expect(described_class.new(Array.new(1_001, 0.0), Array.new(2_001, 1.0)).names.map(&:first)).to eq([0, 500, 1_000, 1_500, 2_000])
  end

  it "reads the start, every few sessions, the end of the newer line and the end", :aggregate_failures do
    long = described_class.new(Array.new(301, 1.0), Array.new(1_001, 2.0))
    sessions = long.readings.map(&:session)

    expect(sessions).to include(0, 300, 1_000)
    expect(sessions.size).to be <= 152
    expect(long.readings.last).to have_attributes(newer: nil, older: 2.0, across: 100.0)
  end

  it "keeps the peak of a line that is drawn with fewer points" do
    values = Array.new(2_001) { |i| i == 1_234 ? 500.0 : 1.0 }

    expect(described_class.new(values, values).newer_line).to include("61.7,0.0")
  end
end
