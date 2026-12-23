# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::TrixCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double(Assets::Value, close: close, date: i.days.ago.to_date)
      end
    end

    context "basic correctness" do
      it "returns nil while warming up" do
        values = build_values([1, 2, 3, 4, 5])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result.first).to be_nil
      end

      it "output length matches asset_values length" do
        values = build_values((1..30).to_a)
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result.length).to eq(30)
      end

      it "returns zero on a perfectly flat series" do
        values = build_values([100.0] * 30)
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result.compact).to be_present.and all(be_within(0.0001).of(0.0))
      end

      it "produces positive values on a steadily rising series" do
        values = build_values((100..129).map(&:to_f))
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result.compact.last).to be > 0
      end
    end

    context "when period exceeds data length" do
      it "returns all nils" do
        values = build_values([10, 20])
        result = described_class.call(asset_values: values, period: 5).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "with empty input" do
      it "returns an empty array" do
        result = described_class.call(asset_values: [], period: 9).fetch(:value)

        expect(result).to eq([])
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values((1..20).to_a)
        values = build_values((21..30).to_a)
        result = described_class.call(asset_values: values, period: 3, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(values.length)
      end
    end
  end
end
