# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::VwapCalculatorService do
  describe ".call" do
    def build_values(highs, lows, closes, volumes)
      highs.each_with_index.map do |high, i|
        instance_double(Assets::Value, high: high, low: lows[i], close: closes[i], volume: volumes[i])
      end
    end

    context "with empty input" do
      it "returns an empty array" do
        expect(described_class.call(asset_values: []).fetch(:value)).to eq([])
      end
    end

    context "basic correctness" do
      it "returns the same number of values as input" do
        values = build_values([10, 12, 11], [8, 9, 9], [9, 11, 10], [100, 200, 150])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.length).to eq(3)
      end

      context "volume is non-zero" do
        it "first value equals the typical price" do
          values = build_values([12.0], [8.0], [10.0], [100.0])
          # TP = (12+8+10)/3 = 10.0 ; VWAP = 10.0*100/100 = 10.0
          result = described_class.call(asset_values: values).fetch(:value)

          expect(result.first).to be_within(0.001).of(10.0)
        end
      end

      it "produces a cumulative weighted average" do
        # Bar1: H=10 L=8  C=9  V=100  → TP=9,   cumTPV=900,  cumV=100,  VWAP=9.0
        # Bar2: H=12 L=10 C=11 V=200  → TP=11,  cumTPV=3100, cumV=300,  VWAP≈10.33
        values = build_values([10.0, 12.0], [8.0, 10.0], [9.0, 11.0], [100.0, 200.0])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result[0]).to be_within(0.001).of(9.0)
        expect(result[1]).to be_within(0.001).of(3100.0 / 300.0)
      end
    end

    context "with warmup values" do
      it "ignores warmup values" do
        warmup = build_values([50.0], [40.0], [45.0], [1000.0])
        values = build_values([10.0, 12.0], [8.0, 10.0], [9.0, 11.0], [100.0, 200.0])

        expect(described_class.call(asset_values: values, warmup_values: warmup).fetch(:value))
          .to eq(described_class.call(asset_values: values).fetch(:value))
      end
    end

    context "edge cases" do
      it "returns nil for bars with zero volume" do
        values = build_values([10.0], [8.0], [9.0], [0.0])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.first).to be_nil
      end
    end
  end
end
