# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ChoppinessIndexCalculatorService do
  describe ".call" do
    def build_values(highs, lows, closes)
      highs.zip(lows, closes).map.with_index do |(h, l, c), i|
        instance_double("AssetValue", high: h, low: l, close: c, date: i.days.ago.to_date)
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

      it "returns values between 0 and 100" do
        n = 30
        highs  = Array.new(n) { |i| 100 + (i % 5) + 2 }
        lows   = Array.new(n) { |i| 100 + (i % 5) - 2 }
        closes = Array.new(n) { |i| 100 + (i % 5) }
        values = build_values(highs, lows, closes)
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        result.compact.each do |chop|
          expect(chop).to be_between(0, 100)
        end
      end
    end
  end
end
