# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::WilliamsRCalculatorService do
  describe ".call" do
    def build_values(highs, lows, closes)
      highs.each_with_index.map do |high, i|
        instance_double("AssetValue", high: high, low: lows[i], close: closes[i])
      end
    end

    context "with insufficient data" do
      it "returns all nils for fewer bars than period" do
        values = build_values([10], [8], [9])
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns nil until period bars are available, then values" do
        highs  = Array.new(20) { |i| 100 + i }
        lows   = Array.new(20) { |i| 90 + i }
        closes = Array.new(20) { |i| 95 + i }
        values = build_values(highs, lows, closes)
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result.first(13)).to all(be_nil)
        expect(result[13]).not_to be_nil
      end

      it "returns values in the -100..0 range" do
        highs  = Array.new(30) { |i| 100 + (i % 5) }
        lows   = Array.new(30) { |i| 90 + (i % 5) }
        closes = Array.new(30) { |i| 95 + (i % 5) }
        values = build_values(highs, lows, closes)
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        result.compact.each do |wr|
          expect(wr).to be_between(-100, 0)
        end
      end
    end

    context "known-vector test" do
      context "close equals the highest high in the window" do
        it "returns 0.0" do
          values = build_values(Array.new(5, 10.0), Array.new(5, 5.0), Array.new(5, 10.0))
          result = described_class.call(asset_values: values, period: 5).fetch(:value)

          expect(result.last).to be_within(0.01).of(0.0)
        end
      end

      context "close equals the lowest low in the window" do
        it "returns -100.0" do
          values = build_values(Array.new(5, 10.0), Array.new(5, 5.0), Array.new(5, 5.0))
          result = described_class.call(asset_values: values, period: 5).fetch(:value)

          expect(result.last).to be_within(0.01).of(-100.0)
        end
      end
    end

    context "edge cases" do
      context "high equals low (zero range)" do
        it "returns -50.0" do
          values = build_values(Array.new(5, 10.0), Array.new(5, 10.0), Array.new(5, 10.0))
          result = described_class.call(asset_values: values, period: 5).fetch(:value)

          expect(result.last).to eq(-50.0)
        end
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(13, 100.0), Array.new(13, 90.0), Array.new(13, 95.0))
        values = build_values([102.0, 103.0], [92.0, 93.0], [101.0, 102.0])
        result = described_class.call(asset_values: values, period: 14, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(values.length)
      end
    end
  end
end
