# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Ranges do
  subject(:chart) { described_class.new({ a: [-40, 50, 10], b: [5, 20, nil] }) }

  it "draws each column from its low to its high value, cut at zero", :aggregate_failures do
    expect(chart.middles).to eq([25.0, 75.0])
    expect(chart.above).to eq("M21.5,0.0h7.0V55.6h-7.0zM71.5,33.3h7.0V50.0h-7.0z")
    expect(chart.below).to eq("M21.5,55.6h7.0V100.0h-7.0z")
  end

  it "marks the third value across its column, a little wider, where there is one" do
    expect(chart.marks).to eq("M20.5,44.4h9.0")
  end

  it "fills the room of many columns, and keeps a few of them from getting too wide" do
    widths = [4, 12, 70].map { |count| described_class.new((1..count).index_with { [0, it] }).above[/h([\d.]+)/, 1] }

    expect(widths).to eq(%w[7.0 5.83 1.0])
  end

  it "lets a few columns fill a narrow picture" do
    expect(described_class.new({ a: [0, 1], b: [0, 2] }, widest_room: 25.0).above).to eq("M16.25,50.0h17.5V100.0h-17.5zM66.25,0.0h17.5V100.0h-17.5z")
  end

  describe "the round values of its scale" do
    def scaled(*values) = described_class.new(values.index_with { [it, it] })
    def levels(...) = scaled(...).levels.map(&:value)

    it "takes a few of them, zero included", :aggregate_failures do
      expect(levels(2.1, -1.9)).to eq([-1, 0, 1, 2])
      expect(levels(34, -49)).to eq([-40, -20, 0, 20])
      expect(levels(0.05, -0.021)).to eq([-0.02, 0, 0.02, 0.04])
      expect(levels(0, 0)).to include(0)
    end

    it "takes more of them on request" do
      values = { a: [-42.6, 90.9] }

      expect([5, 7].map { |most| described_class.new(values, most_steps: most).levels.map(&:value) }).to eq([[0, 50], [-40, -20, 0, 20, 40, 60, 80]])
    end

    it "gives the decimals that tell them apart", :aggregate_failures do
      expect(scaled(-49, 34).precision).to eq(0)
      expect(scaled(-0.021, 0.05).precision).to eq(2)
      expect(scaled(0.5, 1.4).precision).to eq(1)
    end
  end
end
