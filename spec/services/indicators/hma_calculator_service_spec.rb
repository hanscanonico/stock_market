# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::HmaCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double("Assets::Value", close: close, date: i.days.ago.to_date)
      end
    end

    context "basic correctness" do
      it "returns nil for early entries that cannot be computed" do
        values = build_values((1..10).to_a)
        result = described_class.call(asset_values: values, period: 4).fetch(:value)

        expect(result.first).to be_nil
      end

      it "output length matches asset_values length" do
        values = build_values((1..20).to_a)
        result = described_class.call(asset_values: values, period: 4).fetch(:value)

        expect(result.length).to eq(20)
      end

      it "produces non-nil values once sufficient data is available" do
        values = build_values((1..20).to_a)
        result = described_class.call(asset_values: values, period: 4).fetch(:value)

        expect(result.compact).not_to be_empty
      end

      it "tracks price more closely than WMA at the same period on a trending series" do
        closes = (1..30).map(&:to_f)
        values = build_values(closes)

        hma_result = described_class.call(asset_values: values, period: 10).fetch(:value)
        wma_result = Indicators::WmaCalculatorService.call(asset_values: values, period: 10).fetch(:value)

        expect(hma_result.compact.last).to be > wma_result.compact.last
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
        result = described_class.call(asset_values: values, period: 9, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(values.length)
      end
    end
  end
end
