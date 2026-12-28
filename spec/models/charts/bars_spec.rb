# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Bars do
  def places(bars, *values) = values.map { |value| [bars.start_of(value), bars.size_of(value)] }

  it "draws gains to the right of zero and losses to its left", :aggregate_failures do
    bars = described_class.new([30, 10, -10])

    expect(bars.zero).to eq(25.0)
    expect(places(bars, 30, 10, -10)).to eq([[25.0, 75.0], [25.0, 25.0], [0.0, 25.0]])
  end

  it "leaves no room on a side without a bar", :aggregate_failures do
    expect(described_class.new([20, 5]).zero).to eq(0.0)
    expect(described_class.new([-20, -5]).zero).to eq(100.0)
  end

  it "keeps the bars of a quiet period short" do
    expect(places(described_class.new([0.5, -0.5]), 0.5, -0.5)).to eq([[50.0, 5.0], [45.0, 5.0]])
  end
end
