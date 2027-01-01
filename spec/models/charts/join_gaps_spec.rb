# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::JoinGaps do
  subject(:chart) { described_class.new(lines) }

  # Twenty stocks, the nth ahead of the index by n% a year after, and as far behind it a year before.
  let(:lines) { (1..20).map { |n| { -12 => 1 - (n / 100.0), 0 => 1.0, 12 => 1 + (n / 100.0) } } }

  it "draws the middle stock and the middle half, month by month", :aggregate_failures do
    expect(chart.points.map { [it.months, it.middle.round(1), it.low.round, it.high.round] })
      .to eq([[-12, -10.5, -15, -6], [0, 0.0, 0, 0], [12, 10.5, 6, 15]])
    expect(chart.middle).to match(/\AM0.0,[\d.]+L50.0,[\d.]+L100.0,[\d.]+\z/)
    expect(chart.band).to end_with("Z")
    expect(chart.names.map(&:first)).to eq([-12, 0, 12])
  end

  it "leaves out a month with too few stocks" do
    expect(described_class.new(lines + [{ 24 => 2.0 }]).points.map(&:months)).to eq([-12, 0, 12])
  end
end
