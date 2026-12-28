# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Columns do
  subject(:chart) { described_class.new({ a: [3, 1], b: [-1, -0.5], c: [0, 2] }) }

  it "draws each value up or down from zero, over the same share of the box", :aggregate_failures do
    expect(chart.columns.map { |column| [column.top, column.height] }).to eq([[0.0, 75.0], [75.0, 25.0], [75.0, 0.0]])
    expect(chart.columns.map(&:middle)).to eq([16.67, 50.0, 83.33])
    expect(chart.columns.map(&:left)).to eq([13.17, 46.5, 79.83])
  end

  it "marks the second value across its column, a little wider" do
    expect(chart.marks).to eq("M12.17,50.0h9.0M45.5,87.5h9.0M78.83,25.0h9.0")
  end

  it "leaves out the marks of values without a second one, and gives no height to a missing value", :aggregate_failures do
    expect(described_class.new({ a: [3], b: [-1] }).marks).to eq("")
    expect(described_class.new({ a: [3, 2], b: [nil, 1] }).columns.map(&:height)).to eq([100.0, 0.0])
  end

  it "fills the room of many columns, and keeps a few of them from getting too wide" do
    widths = [4, 12, 70].map { |count| described_class.new((1..count).index_with { [it] }).column_width }

    expect(widths).to eq([7.0, 5.83, 1.0])
  end

  describe "the round values of its scale" do
    def scaled(*values) = described_class.new(values.index_with { [it] })
    def levels(...) = scaled(...).levels.map(&:value)

    it "takes a few of them, zero included", :aggregate_failures do
      expect(levels(2.1, -1.9)).to eq([-1, 0, 1, 2])
      expect(levels(34, -49)).to eq([-40, -20, 0, 20])
      expect(levels(0.05, -0.021)).to eq([-0.02, 0, 0.02, 0.04])
      expect(levels(0, 0)).to include(0)
    end

    it "gives the decimals that tell them apart", :aggregate_failures do
      expect(scaled(34, -49).precision).to eq(0)
      expect(scaled(0.05, -0.021).precision).to eq(2)
      expect(scaled(0.5, 1.4).precision).to eq(1)
    end
  end
end
