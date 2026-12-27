# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ElderRayCalculatorService do
  describe ".call" do
    def build_values(highs, lows, closes)
      highs.zip(lows, closes).map.with_index do |(h, l, c), i|
        instance_double(Assets::Value, high: h, low: l, close: c, date: i.days.ago.to_date)
      end
    end

    def trending_values(num)
      build_values(
        Array.new(num) { |i| 100 + i + 1 },
        Array.new(num) { |i| 100 + i - 1 },
        Array.new(num) { |i| 100 + i.to_f }
      )
    end

    context "with insufficient data" do
      it "returns empty bull and bear arrays for fewer bars than period" do
        values = build_values([10], [9], [9.5])
        result = described_class.call(asset_values: values, period: 13)

        expect(result[:bull_power]).to all(be_nil)
        expect(result[:bear_power]).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns a hash with bull_power and bear_power keys" do
        values = trending_values(20)
        result = described_class.call(asset_values: values, period: 13)

        expect(result).to include(:bull_power, :bear_power)
      end

      it "returns arrays of the same length as asset_values" do
        values = trending_values(20)
        result = described_class.call(asset_values: values, period: 13)

        expect(result[:bull_power].length).to eq(20)
        expect(result[:bear_power].length).to eq(20)
      end

      it "bull_power is positive in an uptrend" do
        values = trending_values(25)
        result = described_class.call(asset_values: values, period: 13)

        expect(result[:bull_power].compact).to be_present.and all(be > 0)
      end

      it "bear_power is negative in a downtrend" do
        n = 25
        values = build_values(
          Array.new(n) { |i| 200 - i + 1 },
          Array.new(n) { |i| 200 - i - 1 },
          Array.new(n) { |i| 200 - i.to_f }
        )
        result = described_class.call(asset_values: values, period: 13)

        expect(result[:bear_power].compact).to be_present.and all(be < 0)
      end
    end

    context "with warmup_values" do
      it "returns arrays of the same length as asset_values" do
        warmup = trending_values(12)
        values = trending_values(10)
        result = described_class.call(asset_values: values, period: 13, warmup_values: warmup)

        expect(result[:bull_power].length).to eq(10)
        expect(result[:bear_power].length).to eq(10)
      end
    end
  end
end
