# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Ages do
  subject(:chart) do
    described_class.new(window: 4, others: [[1, 1.2, 1.5, 2, 3], [1, 0.9, 0.8, 0.6, 0.5]], middle: [1, 1, 1.1, 1.2, 1.3],
                        chosen: [1, 0.95, 0.9])
  end

  it "draws each line across the window, the others in one path" do
    expect([chart.chosen, chart.middle, chart.others]).to match([/\AM0.0,[\d.]+L25.0,[\d.]+L50.0,[\d.]+\z/,
                                                                 /\AM0.0,.*L100.0,[\d.]+\z/, /\AM0.0,.*M0.0,.*\z/])
  end

  it "marks the first close among round levels inside the box", :aggregate_failures do
    expect(chart.levels.map(&:value)).to include(1)
    expect(chart.levels.select(&:marked).map(&:value)).to eq([1])
    expect(chart.levels.map(&:height)).to all(be_between(0, 100))
  end

  it "names the sessions along the window, and reads up to the last session of the one chosen", :aggregate_failures do
    expect(chart.names).to eq([[0, 0.0], [1, 25.0], [2, 50.0], [3, 75.0], [4, 100.0]])
    expect(chart.readings.map { [it.session, it.chosen, it.middle] }).to eq([[0, 1, 1], [1, 0.95, 1], [2, 0.9, 1.1]])
  end

  it "keeps the furthest of the others out of the box" do
    wide = described_class.new(window: 2, others: [[1, 1, 1], [1, 1, 1.1], [1, 1, 50]], middle: [1, 1, 1.1], chosen: [1, 1.05])

    expect(wide.levels.map(&:value).max).to be < 50
  end
end
