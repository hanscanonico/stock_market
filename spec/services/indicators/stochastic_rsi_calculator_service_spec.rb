# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::StochasticRsiCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double(Assets::Value, close: close.to_f, high: close.to_f, low: close.to_f,
                                       date: i.days.ago.to_date)
      end
    end

    context "with insufficient data" do
      it "returns nil-filled k and d arrays" do
        values = build_values(Array.new(10, 100.0))
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:k]).to all(be_nil)
        expect(result[:d]).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns k and d arrays of the same size as asset_values" do
        closes = Array.new(60) { |i| 100 + ((i % 10) * 2) }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:k].size).to eq(60)
        expect(result[:d].size).to eq(60)
      end

      it "returns values in 0..100 range once data is sufficient" do
        closes = Array.new(60) { |i| 100 + ((i % 10) * 2) }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:k].compact).to be_present.and all(be_between(0, 100))
        expect(result[:d].compact).to be_present.and all(be_between(0, 100))
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(30) { |i| 95 + (i % 5) })
        values = build_values(Array.new(10) { |i| 100 + (i % 5) })
        result = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        expect(result[:k].length).to eq(10)
        expect(result[:d].length).to eq(10)
      end
    end
  end
end
