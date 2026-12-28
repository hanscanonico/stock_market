# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlerts::Sketch do
  def by_date(*values) = values.each_with_index.to_h { |value, index| [Date.new(2026, 1, 1) + index, value&.to_f] }

  it "draws the lowest and the highest value of each week, and the first and the last" do
    sketch = described_class.new([by_date(10, 14, 11, 8, 12, 9, 9, 9, 9, 13)])

    expect(sketch.lines).to eq(["0,67 33,0 100,100 167,83 300,17"])
  end

  it "draws what the first series is compared with where it has values, on the same scale" do
    sketch = described_class.new([by_date(10, 20, 20), by_date(nil, 15, 10)])

    expect(sketch.lines).to eq(["0,100 150,0 300,0", "150,50 300,100"])
  end

  it "has room for the level, wherever it is", :aggregate_failures do
    sketch = described_class.new([by_date(10, 15, 10)], level: 20)

    expect(sketch.lines).to eq(["0,100 150,50 300,100"])
    expect(sketch.level).to eq(0)
  end

  it "makes a calm year of a price look calm, but not one of an indicator", :aggregate_failures do
    values = by_date(100, 101, 100)

    expect(described_class.new([values], priced: true).lines).to eq(["0,75 150,25 300,75"])
    expect(described_class.new([values]).lines).to eq(["0,100 150,0 300,100"])
  end

  describe "its mark" do
    let(:values) { by_date(10, 13, 11) }

    it "is at the end of the first line" do
      expect(described_class.new([values, by_date(9, 9, 9)], level: 14).mark).to eq([100, 60])
    end

    it "is on the line on a given day, at its end for a later day, and left out for an earlier one" do
      marks = [Date.new(2025, 12, 31), Date.new(2026, 1, 1), Date.new(2026, 1, 2), Date.new(2026, 1, 4)].map do |day|
        described_class.new([values], marked_on: day).mark
      end

      expect(marks).to eq([nil, [0, 100], [50, 0], [100, 67]])
    end
  end
end
