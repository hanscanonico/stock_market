# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ParabolicSarCalculatorService do
  describe ".call" do
    def build_values(highs:, lows:)
      highs.zip(lows).map do |h, l|
        instance_double(Assets::Value, high: h.to_f, low: l.to_f)
      end
    end

    context "with insufficient data" do
      it "returns all nils for empty input" do
        result = described_class.call(asset_values: []).fetch(:value)

        expect(result).to eq([])
      end

      it "returns a single value for a single bar" do
        values = build_values(highs: [105], lows: [95])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.length).to eq(1)
      end
    end

    context "basic correctness" do
      let(:values) do
        closes = Array.new(30) { |i| 100.0 + (i % 5) }
        highs  = closes.map { |c| c + 2 }
        lows   = closes.map { |c| c - 2 }
        build_values(highs: highs, lows: lows)
      end

      it "returns the same length as input" do
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.length).to eq(30)
      end

      it "returns numeric values for all bars" do
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result).to all(be_a(Numeric))
      end
    end

    context "uptrend detection" do
      it "places SAR below price in an uptrend" do
        highs = (1..20).map { |i| 100.0 + i }
        lows  = (1..20).map { |i| 95.0 + i }
        values = build_values(highs: highs, lows: lows)
        result = described_class.call(asset_values: values).fetch(:value)

        last_sar = result.last
        last_low = lows.last
        expect(last_sar).to be < last_low
      end
    end

    context "downtrend detection" do
      it "places SAR above price in a downtrend" do
        highs = (1..20).map { |i| 200.0 - i }
        lows  = (1..20).map { |i| 195.0 - i }
        values = build_values(highs: highs, lows: lows)
        result = described_class.call(asset_values: values).fetch(:value)

        last_sar = result.last
        last_high = highs.last
        expect(last_sar).to be > last_high
      end
    end

    context "custom params" do
      it "accepts custom step and max" do
        highs = Array.new(30) { |i| 100.0 + i }
        lows  = Array.new(30) { |i| 95.0 + i }
        values = build_values(highs: highs, lows: lows)

        expect do
          described_class.call(asset_values: values, params: { step: 0.01, max: 0.1 }).fetch(:value)
        end.not_to raise_error
      end
    end

    context "with warmup values" do
      it "returns the same length as asset_values" do
        warmup = build_values(highs: Array.new(10, 105.0), lows: Array.new(10, 95.0))
        values = build_values(highs: Array.new(5, 106.0), lows: Array.new(5, 96.0))

        result = described_class.call(asset_values: values, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
