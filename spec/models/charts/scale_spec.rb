# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Scale do
  def heights(values, least: 1) = values.map { |value| described_class.new(values, least: least, height: 100.0).height_of(value) }

  it "puts the highest value at the top of the box and the lowest at the bottom" do
    expect(heights([10, 30, 15])).to eq([100.0, 0.0, 75.0])
  end

  it "keeps values that hardly move around the middle", :aggregate_failures do
    expect(heights([100, 101], least: 10)).to eq([55.0, 45.0])
    expect(heights([5, 5], least: 0)).to eq([50.0, 50.0])
  end

  it "finds the round values up to both edges, whatever floats make of them" do
    scale = described_class.new([0, 0.3], least: 0, height: 100.0)

    expect(scale.round_values(scale.round_step(5))).to eq([0, 0.1, 0.2, 0.3].map(&:rationalize))
  end

  it "takes a finer step rather than two round values, unless it crowds the box", :aggregate_failures do
    values = lambda do |low, high, most = 5|
      scale = described_class.new([low, high], least: 0, height: 100.0)
      scale.round_values(scale.round_step(most))
    end

    expect(values.call(-98.0, 198.0)).to eq([-50, 0, 50, 100, 150])
    expect(values.call(0.0, 9_000.0, 4)).to eq([0, 2_000, 4_000, 6_000, 8_000])
    expect(values.call(0.0, 50.0)).to eq([0, 10, 20, 30, 40, 50])
    expect(values.call(0.0, 101.0)).to eq([0, 50, 100])
    expect(values.call(-98.0, 198.0, 4)).to eq([-50, 0, 50, 100, 150])
    expect(values.call(-42.6, 90.9)).to eq([0, 50])
  end
end
