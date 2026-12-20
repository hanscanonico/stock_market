# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::CoppockCurveCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map { |c| instance_double(Assets::Value, close: c.to_f) }
    end

    context "with insufficient data" do
      it "returns all nils" do
        values = build_values(Array.new(10) { |i| 100.0 + i })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns the same length as asset_values" do
        values = build_values(Array.new(40) { |i| 100.0 + i })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.length).to eq(40)
      end

      it "returns nil before min_valid index" do
        values = build_values(Array.new(40) { |i| 100.0 + i })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.first(23)).to all(be_nil)
      end

      it "returns non-nil values after min_valid index" do
        values = build_values(Array.new(40) { |i| 100.0 + i })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.last(17).compact).not_to be_empty
      end
    end

    context "known-vector test" do
      it "returns a positive value for a steadily rising series" do
        values = build_values(Array.new(40) { |i| 100.0 + i })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.compact.last).to be > 0
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(25) { 100.0 })
        values = build_values(Array.new(5) { |i| 100.0 + i })
        result = described_class.call(asset_values: values, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
