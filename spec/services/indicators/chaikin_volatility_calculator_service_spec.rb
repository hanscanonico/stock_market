# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ChaikinVolatilityCalculatorService do
  describe ".call" do
    def build_values(bars)
      bars.map do |b|
        instance_double(Assets::Value, high: b[:h].to_f, low: b[:l].to_f)
      end
    end

    def flat_bars(count, high: 110.0, low: 90.0)
      Array.new(count) { { h: high, l: low } }
    end

    context "with insufficient data" do
      it "returns all nils" do
        values = build_values(flat_bars(5))
        result = described_class.call(asset_values: values, warmup_values: [],
                                      params: { period: 10, smooth: 10 }).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns the same length as asset_values" do
        values = build_values(flat_bars(30))
        result = described_class.call(asset_values: values, warmup_values: [],
                                      params: { period: 10, smooth: 10 }).fetch(:value)

        expect(result.length).to eq(30)
      end

      it "returns nil before enough bars are available" do
        values = build_values(flat_bars(30))
        result = described_class.call(asset_values: values, warmup_values: [],
                                      params: { period: 10, smooth: 10 }).fetch(:value)

        expect(result.first(19)).to all(be_nil)
      end
    end

    context "known-vector test" do
      it "returns zero for a constant HL range" do
        values = build_values(flat_bars(30, high: 110.0, low: 90.0))
        result = described_class.call(asset_values: values, warmup_values: [],
                                      params: { period: 10, smooth: 10 }).fetch(:value)

        expect(result.compact).to be_present.and all(be_within(0.0001).of(0.0))
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(flat_bars(20))
        values = build_values(flat_bars(5))
        result = described_class.call(asset_values: values, warmup_values: warmup,
                                      params: { period: 10, smooth: 10 }).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
