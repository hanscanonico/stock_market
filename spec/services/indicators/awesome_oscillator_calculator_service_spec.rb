# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::AwesomeOscillatorCalculatorService do
  describe ".call" do
    def build_values(highs, lows)
      highs.each_with_index.map do |high, i|
        instance_double(Assets::Value, high: high.to_f, low: lows[i].to_f)
      end
    end

    def flat_values(count, high = 102.0, low = 98.0)
      build_values(Array.new(count, high), Array.new(count, low))
    end

    context "with insufficient data" do
      context "fewer than 34 bars" do
        it "returns all nils" do
          values = build_values(Array.new(30, 105.0), Array.new(30, 95.0))
          result = described_class.call(asset_values: values).fetch(:value)

          expect(result).to all(be_nil)
        end
      end
    end

    context "basic correctness" do
      it "returns the same length as asset_values" do
        values = flat_values(50)
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.length).to eq(50)
      end

      it "returns nil before 34 bars of data" do
        values = flat_values(50)
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.first(33)).to all(be_nil)
      end

      it "returns zero for perfectly flat data (SMA5 = SMA34)" do
        values = flat_values(50)
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.compact.last).to be_within(0.0001).of(0.0)
      end
    end

    context "known-vector test" do
      context "short-term median above long-term median" do
        it "returns a positive AO" do
          # Prices rise sharply in the last 5 bars so SMA5 > SMA34
          lows  = Array.new(34, 90.0) + Array.new(5, 95.0)
          highs = Array.new(34, 100.0) + Array.new(5, 115.0)
          values = build_values(highs, lows)
          result = described_class.call(asset_values: values).fetch(:value)

          expect(result.compact.last).to be > 0
        end
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = flat_values(33)
        values = flat_values(5)
        result = described_class.call(asset_values: values, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
