# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::KamaCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double(Assets::Value, close: close, date: i.days.ago.to_date)
      end
    end

    context "with insufficient data" do
      it "returns all nils for fewer closes than period" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 10).fetch(:value)

        expect(result).to all(be_nil)
      end

      it "returns an empty array for empty input" do
        result = described_class.call(asset_values: [], period: 10).fetch(:value)

        expect(result).to eq([])
      end
    end

    context "basic correctness" do
      it "returns nil until period closes are available, then a value" do
        closes = Array.new(25) { |i| 100 + i }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 10).fetch(:value)

        expect(result.first(9)).to all(be_nil)
        expect(result[9]).not_to be_nil
      end

      it "returns an array of the same length as asset_values" do
        closes = Array.new(30) { |i| 50 + i }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 10).fetch(:value)

        expect(result.length).to eq(values.length)
      end

      it "tracks price closely in a strong trend" do
        closes = (1..30).map { |i| i * 10.0 }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 10).fetch(:value)

        last_kama = result.last
        last_close = closes.last
        expect(last_kama).to be_within(last_close * 0.1).of(last_close)
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(9) { |i| 100 + i })
        values = build_values([109, 110, 111, 112, 113])
        result = described_class.call(asset_values: values, period: 10, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(values.length)
      end

      it "produces non-nil values sooner than without warmup" do
        closes = Array.new(20) { |i| 100 + i }
        values = build_values(closes)

        without_warmup = described_class.call(asset_values: values, period: 10).fetch(:value)
        warmup = build_values(Array.new(9) { |i| 90 + i })
        with_warmup = described_class.call(asset_values: values, period: 10, warmup_values: warmup).fetch(:value)

        first_without = without_warmup.find_index { |v| !v.nil? }
        first_with    = with_warmup.find_index { |v| !v.nil? }
        expect(first_with).to be < first_without
      end
    end
  end
end
