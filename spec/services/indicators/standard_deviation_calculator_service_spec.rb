# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::StandardDeviationCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map { |c| instance_double(Assets::Value, close: c.to_f) }
    end

    context "with insufficient data" do
      it "returns all nils for period >= data size" do
        values = build_values([100, 105])
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns the same length as asset_values" do
        values = build_values(Array.new(30) { |i| 100.0 + i })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.length).to eq(30)
      end

      it "returns nil before period bars are available" do
        values = build_values(Array.new(25) { |i| 100.0 + i })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.first(19)).to all(be_nil)
      end

      it "returns non-nil values after period bars are available" do
        values = build_values(Array.new(25) { |i| 100.0 + i })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.last(6)).to all(be > 0)
      end
    end

    context "known-vector test" do
      it "returns zero for a constant series" do
        values = build_values(Array.new(10, 100.0))
        result = described_class.call(asset_values: values, period: 5).fetch(:value)

        expect(result.compact).to be_present.and all(be_within(0.0001).of(0.0))
      end

      it "returns a positive value for a varying series" do
        values = build_values([100.0, 102.0, 98.0, 101.0, 99.0])
        result = described_class.call(asset_values: values, period: 5).fetch(:value)

        expect(result.last).to be > 0
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(15) { 100.0 })
        values = build_values(Array.new(5) { |i| 100.0 + i })
        result = described_class.call(asset_values: values, period: 20, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
