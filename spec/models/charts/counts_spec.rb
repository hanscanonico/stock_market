# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Counts do
  it "draws the first count up from zero and the second one down from it", :aggregate_failures do
    chart = described_class.new({ a: [3, 1], b: [0, 0] })

    expect(chart.above).to eq("M21.5,0.0h7.0V75.0h-7.0z")
    expect(chart.below).to eq("M21.5,75.0h7.0V100.0h-7.0z")
  end

  it "draws nothing below zero for a single count" do
    expect(described_class.new({ a: [3], b: [2] }).below).to eq("")
  end

  it "has whole numbers on its scale", :aggregate_failures do
    expect(described_class.new({ a: [2, 1] }).levels.map(&:value)).to eq([-1, 0, 1, 2])
    expect(described_class.new({ a: [77] }).levels.map(&:value)).to eq([0, 20, 40, 60])
    expect(described_class.new({ a: [0] }).levels.map(&:value)).to eq([0])
  end
end
