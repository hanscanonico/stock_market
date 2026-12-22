# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::SmaCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double(Assets::Value, close: close, date: i.days.ago.to_date)
      end
    end

    context "basic correctness" do
      it "returns nil for the first period - 1 entries, then rolling averages" do
        values = build_values([10, 20, 30, 40])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result).to eq([nil, nil, 20.0, 30.0])
      end
    end

    context "with period of 1" do
      it "returns the original close values" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 1).fetch(:value)

        expect(result).to eq([10.0, 20.0, 30.0])
      end
    end

    context "when period equals data length" do
      it "returns a single average value preceded by nils" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result).to eq([nil, nil, 20.0])
      end
    end

    context "when period is greater than data length" do
      it "returns all nils" do
        values = build_values([10, 20])
        result = described_class.call(asset_values: values, period: 5).fetch(:value)

        expect(result).to eq([nil, nil])
      end
    end

    context "with empty input" do
      it "returns an empty array" do
        result = described_class.call(asset_values: [], period: 20).fetch(:value)

        expect(result).to eq([])
      end
    end

    context "with decimal close prices" do
      it "calculates the average correctly" do
        values = build_values([100.5, 200.5, 300.0])
        result = described_class.call(asset_values: values, period: 2).fetch(:value)

        expect(result[1]).to be_within(0.001).of(150.5)
        expect(result[2]).to be_within(0.001).of(250.25)
      end
    end

    context "with stored prices" do
      it "averages each window exactly" do
        values = build_values(%w[0.1 0.2 0.3 1000.0001 0.5].map(&:to_d))
        result = described_class.call(asset_values: values, period: 2).fetch(:value)

        expect(result).to eq([nil, *%w[0.15 0.25 500.15005 500.25005].map(&:to_d)])
      end

      it "returns nils on a history shorter than the period" do
        values = build_values([10.to_d, 20.to_d])

        expect(described_class.call(asset_values: values, period: 5).fetch(:value)).to eq([nil, nil])
      end
    end

    context "with the floats of an Arena replay" do
      it "adds each window up on its own, so that a large price leaves no trace" do
        values = build_values([1e16, 1.0, 1.0, 1.0])
        result = described_class.call(asset_values: values, period: 2).fetch(:value)

        expect(result.last(2)).to eq([1.0, 1.0])
      end
    end

    context "with warmup_values" do
      it "produces a non-nil first value given sufficient warmup" do
        warmup = build_values([10, 20, 30])
        values  = build_values([40, 50])
        result  = described_class.call(asset_values: values, period: 3, warmup_values: warmup).fetch(:value)

        expect(result).to eq([30.0, 40.0])
      end

      it "returns the same length as asset_values" do
        warmup = build_values([1, 2, 3, 4, 5])
        values  = build_values([6, 7, 8])
        result  = described_class.call(asset_values: values, period: 3, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(values.length)
      end

      it "falls back to nil for insufficient warmup" do
        warmup = build_values([10])
        values  = build_values([20, 30])
        result  = described_class.call(asset_values: values, period: 3, warmup_values: warmup).fetch(:value)

        expect(result.first).to be_nil
        expect(result.last).to eq(20.0)
      end

      it "behaves identically to no warmup given an empty warmup array" do
        values = build_values([10, 20, 30, 40])
        expect(described_class.call(asset_values: values, period: 3, warmup_values: []).fetch(:value)).to \
          eq(described_class.call(asset_values: values, period: 3).fetch(:value))
      end
    end
  end
end
