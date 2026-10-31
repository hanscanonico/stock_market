# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::DemaCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double("Assets::Value", close: close, date: i.days.ago.to_date)
      end
    end

    context "basic correctness" do
      it "returns nil while warming up" do
        values = build_values([1, 2, 3, 4, 5])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result.first).to be_nil
      end

      it "output length matches asset_values length" do
        values = build_values((1..20).to_a)
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result.length).to eq(20)
      end

      it "follows price more closely than EMA on a trending series" do
        closes = (1..30).map(&:to_f)
        values = build_values(closes)

        dema_last = described_class.call(asset_values: values, period: 5).fetch(:value).compact.last
        ema_last = Indicators::EmaCalculatorService.call(asset_values: values, period: 5).fetch(:value).compact.last

        expect(dema_last).to be > ema_last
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
        result = described_class.call(asset_values: [], period: 10).fetch(:value)

        expect(result).to eq([])
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values((1..10).to_a)
        values = build_values((11..15).to_a)
        result = described_class.call(asset_values: values, period: 3, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(values.length)
      end
    end
  end
end
