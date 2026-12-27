# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Columns do
  subject(:chart) { described_class.new([[3, 1], [-1, -0.5], [0, 2]]) }

  it "draws each value up or down from zero, over the same share of the box", :aggregate_failures do
    expect(chart.columns.map { |column| [column.top, column.height] }).to eq([[0.0, 75.0], [75.0, 25.0], [75.0, 0.0]])
    expect(chart.columns.map(&:middle)).to eq([16.67, 50.0, 83.33])
    expect(chart.columns.map(&:left)).to eq([14.22, 47.55, 80.88])
  end

  it "marks the second value across its column, a little wider" do
    expect(chart.marks).to eq("M13.52,50.0h6.3M46.85,87.5h6.3M80.18,25.0h6.3")
  end

  it "leaves out the marks of values without a second one" do
    expect(described_class.new([[3], [-1]]).marks).to eq("")
  end

  it "fills the room of many columns, and keeps a few of them thin" do
    widths = [4, 12, 70].map { |count| described_class.new((1..count).zip).column_width }

    expect(widths).to eq([4.9, 4.9, 1.0])
  end

  describe "the round values of its scale" do
    def levels(*values) = described_class.new(values.zip).levels.map(&:value)

    it "takes a few of them, zero included", :aggregate_failures do
      expect(levels(2.1, -1.9)).to eq([-1, 0, 1, 2])
      expect(levels(34, -49)).to eq([-40, -20, 0, 20])
      expect(levels(0.05, -0.021)).to eq([-0.02, 0, 0.02, 0.04])
      expect(levels(0, 0)).to include(0)
    end

    it "gives the decimals that tell them apart", :aggregate_failures do
      expect(described_class.new([[34], [-49]]).precision).to eq(0)
      expect(described_class.new([[0.05], [-0.021]]).precision).to eq(2)
      expect(described_class.new([[0.5], [1.4]]).precision).to eq(1)
    end
  end
end
