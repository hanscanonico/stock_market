# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ChaikinOscillatorCalculatorService do
  describe ".call" do
    def build_values(highs, lows, closes, volumes)
      highs.zip(lows, closes, volumes).map.with_index do |(h, l, c, v), i|
        instance_double(Assets::Value, high: h, low: l, close: c, volume: v, date: i.days.ago.to_date)
      end
    end

    def uniform_values(num, high: 110, low: 90, close: 100, volume: 1000)
      build_values(Array.new(num, high), Array.new(num, low), Array.new(num, close), Array.new(num, volume))
    end

    context "with insufficient data" do
      it "returns all nils for fewer than 10 bars" do
        values = uniform_values(5)
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns the same length as asset_values" do
        values = uniform_values(20)
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.length).to eq(20)
      end

      it "returns non-nil values after the slow EMA period" do
        values = uniform_values(20)
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.compact).not_to be_empty
      end

      it "returns 0.0 for perfectly neutral (midpoint close) bars" do
        values = uniform_values(20, high: 110, low: 90, close: 100, volume: 1000)
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.compact).to be_present.and all(be_within(0.01).of(0.0))
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = uniform_values(10)
        values = uniform_values(15)
        result = described_class.call(asset_values: values, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(15)
      end
    end
  end
end
