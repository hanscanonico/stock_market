# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::WmaCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double("Assets::Value", close: close, date: i.days.ago.to_date)
      end
    end

    context "basic correctness" do
      it "computes weighted averages with linearly increasing weights" do
        # period=3, closes=[1,2,3]
        # WMA = (1*1 + 2*2 + 3*3) / (1+2+3) = 14/6 ≈ 2.333
        values = build_values([1, 2, 3])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result[2]).to be_within(0.001).of(14.0 / 6.0)
      end

      it "returns nil for the first period - 1 entries" do
        values = build_values([10, 20, 30, 40])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result[0]).to be_nil
        expect(result[1]).to be_nil
        expect(result[2]).not_to be_nil
      end

      it "output length matches asset_values length" do
        values = build_values([10, 20, 30, 40, 50])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result.length).to eq(5)
      end

      it "gives more weight to recent values than SMA on an uptrend" do
        values = build_values([1, 2, 3, 4, 5])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)
        sma_last = (3 + 4 + 5) / 3.0

        expect(result.last).to be > sma_last
      end
    end

    context "with period of 1" do
      it "returns the original close values" do
        values = build_values([10.0, 20.0, 30.0])
        result = described_class.call(asset_values: values, period: 1).fetch(:value)

        expect(result).to eq([10.0, 20.0, 30.0])
      end
    end

    context "when period exceeds data length" do
      it "returns all nils" do
        values = build_values([10, 20])
        result = described_class.call(asset_values: values, period: 5).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "with empty input" do
      it "returns an empty array" do
        result = described_class.call(asset_values: [], period: 20).fetch(:value)

        expect(result).to eq([])
      end
    end

    context "with warmup_values" do
      it "produces a non-nil first value given sufficient warmup" do
        warmup = build_values([10, 20])
        values = build_values([30])
        result = described_class.call(asset_values: values, period: 3, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(1)
        expect(result.first).not_to be_nil
      end

      it "returns the same length as asset_values" do
        warmup = build_values([1, 2, 3])
        values = build_values([4, 5, 6])
        result = described_class.call(asset_values: values, period: 3, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(values.length)
      end
    end
  end
end
