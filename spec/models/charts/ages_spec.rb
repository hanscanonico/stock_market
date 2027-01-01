# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Ages do
  subject(:chart) { described_class.new(window: 4, others: others, chosen: [1, 0.95, 0.9]) }

  # Ten earlier stocks: the nth rises by n tenths a session, the tenth falls.
  let(:others) { [*(1..9).map { |n| Array.new(5) { 1 + (n * it / 10.0) } }, [1, 0.9, 0.8, 0.6, 0.5]] }

  it "draws the earlier stocks as two closed bands across the window, the middle one and the one chosen as lines" do
    expect([chart.outer, chart.inner, chart.middle, chart.chosen])
      .to match([/\AM0.0,.*L100.0,.*L0.0,[\d.]+Z\z/, /\AM0.0,.*Z\z/, /\AM0.0,.*L100.0,[\d.]+\z/,
                 /\AM0.0,[\d.]+L25.0,[\d.]+L50.0,[\d.]+\z/])
  end

  it "says how many earlier stocks end above and below the pale band" do
    expect(chart.outside).to have_attributes(session: 4, above: 1, below: 1)
  end

  it "sizes the box to the pale band at the last session, the middle one and the one chosen", :aggregate_failures do
    heights = chart.levels.to_h { [it.value, it.height] }

    expect(chart.levels.select(&:marked).map(&:value)).to eq([1])
    expect(heights.values).to all(be_between(0, 100))
    expect(chart.levels.map(&:value).max).to be < 4.6
  end

  it "names the sessions along the window, and reads up to the last session of the one chosen", :aggregate_failures do
    expect(chart.names).to eq([[0, 0.0], [1, 25.0], [2, 50.0], [3, 75.0], [4, 100.0]])
    expect(chart.readings.map { [it.session, it.chosen, it.middle] })
      .to match([[0, 1, 1.0], [1, 0.95, be_within(1e-9).of(1.45)], [2, 0.9, be_within(1e-9).of(1.9)]])
  end
end
