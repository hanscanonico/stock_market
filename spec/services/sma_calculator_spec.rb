# frozen_string_literal: true

require "rails_helper"

RSpec.describe SmaCalculator do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double("AssetValue", close: close, date: i.days.ago.to_date)
      end
    end

    context "basic correctness" do
      it "returns nil for the first period - 1 entries, then rolling averages" do
        values = build_values([10, 20, 30, 40])
        result = described_class.call(asset_values: values, period: 3)

        expect(result).to eq([nil, nil, 20.0, 30.0])
      end
    end

    context "with period of 1" do
      it "returns the original close values" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 1)

        expect(result).to eq([10.0, 20.0, 30.0])
      end
    end

    context "when period equals data length" do
      it "returns a single average value preceded by nils" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 3)

        expect(result).to eq([nil, nil, 20.0])
      end
    end

    context "when period is greater than data length" do
      it "returns all nils" do
        values = build_values([10, 20])
        result = described_class.call(asset_values: values, period: 5)

        expect(result).to eq([nil, nil])
      end
    end

    context "with empty input" do
      it "returns an empty array" do
        result = described_class.call(asset_values: [], period: 20)

        expect(result).to eq([])
      end
    end

    context "with decimal close prices" do
      it "calculates the average correctly" do
        values = build_values([100.5, 200.5, 300.0])
        result = described_class.call(asset_values: values, period: 2)

        expect(result[1]).to be_within(0.001).of(150.5)
        expect(result[2]).to be_within(0.001).of(250.25)
      end
    end
  end
end
