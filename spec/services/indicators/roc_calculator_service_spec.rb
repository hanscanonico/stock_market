# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::RocCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map { |c| instance_double(Assets::Value, close: c.to_f) }
    end

    context "with insufficient data" do
      it "returns all nils for period >= data size" do
        values = build_values([100, 105, 110])
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns the same length as asset_values" do
        values = build_values(Array.new(20) { |i| 100.0 + i })
        result = described_class.call(asset_values: values, period: 9).fetch(:value)

        expect(result.length).to eq(20)
      end

      it "returns nil before period bars are available" do
        values = build_values(Array.new(20) { |i| 100.0 + i })
        result = described_class.call(asset_values: values, period: 9).fetch(:value)

        expect(result.first(9)).to all(be_nil)
      end
    end

    context "known-vector test" do
      it "computes exact percentage change" do
        values = build_values([100.0, 110.0, 121.0])
        result = described_class.call(asset_values: values, period: 1).fetch(:value)

        expect(result[1]).to be_within(0.01).of(10.0)
        expect(result[2]).to be_within(0.01).of(10.0)
      end

      it "returns a positive value for rising prices" do
        values = build_values(Array.new(20) { |i| 100.0 + i })
        result = described_class.call(asset_values: values, period: 9).fetch(:value)

        expect(result.compact.last).to be > 0
      end

      it "returns a negative value for falling prices" do
        values = build_values(Array.new(20) { |i| 200.0 - i })
        result = described_class.call(asset_values: values, period: 9).fetch(:value)

        expect(result.compact.last).to be < 0
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(14) { 100.0 })
        values = build_values(Array.new(5) { |i| 100.0 + i })
        result = described_class.call(asset_values: values, period: 14, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
