# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Savings do
  subject(:chart) do
    described_class.new([[Date.new(2020, 1, 1), [200, 200]], [Date.new(2020, 1, 11), [450, 400]], [Date.new(2020, 1, 21), [1_000, 600]]])
  end

  it "draws both sums from zero, on the same plain scale" do
    expect(chart.lines).to eq(["M0.0,80.0 50.0,55.0 100.0,0.0", "M0.0,80.0 50.0,60.0 100.0,40.0"])
  end

  it "writes a few round amounts, and marks zero" do
    expect(chart.levels.map { [it.value, it.height, it.marked] }).to eq([[0, 100.0, true], [500, 50.0, false], [1_000, 0.0, false]])
  end
end
