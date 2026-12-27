# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ChoppinessIndexCalculatorService do
  describe ".call" do
    def build_values(highs, lows, closes)
      highs.zip(lows, closes).map.with_index do |(h, l, c), i|
        instance_double(Assets::Value, high: h, low: l, close: c, date: i.days.ago.to_date)
      end
    end

    context "with insufficient data" do
      it "returns all nils for fewer bars than period" do
        values = build_values([10, 11], [9, 10], [9.5, 10.5])
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns nil until period bars are available" do
        n = 20
        highs  = Array.new(n) { |i| 100 + i + 1 }
        lows   = Array.new(n) { |i| 100 + i - 1 }
        closes = Array.new(n) { |i| 100 + i }
        values = build_values(highs, lows, closes)
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result.first(13)).to all(be_nil)
        expect(result[13]).not_to be_nil
      end

      it "returns the same length as asset_values" do
        n = 25
        values = build_values(Array.new(n) { |i| 102 + i }, Array.new(n) { |i| 98 + i }, Array.new(n) { |i| 100 + i })
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result.length).to eq(n)
      end

      it "compares the ranges added up with the span of the period, gaps up and down included" do
        values = build_values([10, 10, 10, 10, 12, 7], [8, 8, 8, 8, 11, 6], [10, 10, 10, 10, 12, 6])
        result = described_class.call(asset_values: values, period: 4).fetch(:value)

        expect(result.first(3)).to all(be_nil)
        # Ranges of 8, 8 and 12 in all, on spans of 2, 4 and 6: ratios of 4, 2 and 2, on a log scale of base 4.
        expect(result.last(3)).to match([100, 50, 50].map { |figure| be_within(1e-9).of(figure) })
      end

      it "has no value on a price that never moved" do
        values = build_values([10] * 5, [10] * 5, [10] * 5)

        expect(described_class.call(asset_values: values, period: 4).fetch(:value)).to all(be_nil)
      end

      it "has no value on flat bars that follow a jump" do
        values = build_values([9, 10, 10], [9, 10, 10], [9, 10, 10])

        expect(described_class.call(asset_values: values, period: 2).fetch(:value).last).to be_nil
      end

      it "has no value on flat bars, even below the first of them" do
        values = build_values([10, 9], [10, 9], [9, 9])

        expect(described_class.call(asset_values: values, period: 2).fetch(:value)).to all(be_nil)
      end

      it "measures a bar whose high is below its low from the close before it" do
        values = build_values([10, 12], [8, 13], [9, 12])
        result = described_class.call(asset_values: values, period: 2).fetch(:value)

        # Ranges of 2 and 4 on a span of 4.
        expect(result.last).to be_within(1e-9).of(100 * Math.log2(1.5))
      end

      it "takes the first bars of the period from the warmup" do
        values = build_values([10, 10, 10, 10, 12, 7], [8, 8, 8, 8, 11, 6], [10, 10, 10, 10, 12, 6])
        result = described_class.call(asset_values: values.last(2), warmup_values: values.first(4), period: 4)

        expect(result).to eq(value: described_class.call(asset_values: values, period: 4).fetch(:value).last(2))
      end

      it "returns values between 0 and 100" do
        n = 30
        highs  = Array.new(n) { |i| 100 + (i % 5) + 2 }
        lows   = Array.new(n) { |i| 100 + (i % 5) - 2 }
        closes = Array.new(n) { |i| 100 + (i % 5) }
        values = build_values(highs, lows, closes)
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result.compact).to be_present.and all(be_between(0, 100))
      end
    end
  end
end
