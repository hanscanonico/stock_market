# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::GrowthColumns do
  def chart(*changes) = described_class.new(changes.each_with_index.to_h { |change, i| [i, [change]] })
  def levels(...) = chart(...).levels.map(&:value)

  it "draws a fall as tall as the rise that makes up for it" do
    expect(chart(100, -50).levels.to_h { |level| [level.value, level.height] }).to include(100 => 0.0, 0 => 50.0, -50 => 100.0)
  end

  it "leaves a common year readable beside an extreme one", :aggregate_failures do
    expect(levels(1369, 95, -74)).to eq([-50, 0, 100, 300, 1000])
    expect(chart(1369, 95, -74).above).to eq("M13.17,0.0h7.0V66.6h-7.0zM46.5,50.1h7.0V66.6h-7.0z")
  end

  it "keeps its lines apart, inside the values", :aggregate_failures do
    expect(levels(45, -47)).to eq([-20, 0, 20])
    expect(levels(5)).to eq([0, 1, 2, 3, 5])
    expect(levels(10, -97)).to eq([-95, -90, -80, -50, 0])
  end

  it "gives the decimals of its closest line", :aggregate_failures do
    expect(chart(1369, -74).precision).to eq(0)
    expect(chart(0.6, -0.4).precision).to eq(1)
    expect(chart(0).precision).to eq(0)
  end

  it "fits changes that have a logarithm", :aggregate_failures do
    expect(described_class).to be_fit([12, -99.9])
    expect(described_class).not_to be_fit([12, -100])
    expect(described_class).not_to be_fit([Float::INFINITY])
    expect(described_class).not_to be_fit([Float::NAN])
  end
end
