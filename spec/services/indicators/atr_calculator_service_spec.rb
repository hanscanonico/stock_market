# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::AtrCalculatorService do
  describe ".call" do
    def build_values(closes, highs: nil, lows: nil)
      closes.each_with_index.map do |close, i|
        high = highs ? highs[i] : close + 2
        low  = lows  ? lows[i]  : close - 2
        instance_double(Assets::Value, close: close, high: high, low: low)
      end
    end

    context "with insufficient data" do
      it "returns nil-filled value array matching input length" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:value].size).to eq(3)
        expect(result[:value]).to all(be_nil)
      end

      it "returns empty array for empty input" do
        result = described_class.call(asset_values: [], period: 14)

        expect(result[:value]).to eq([])
      end
    end

    context "basic correctness" do
      let(:values) do
        closes = Array.new(30) { |i| 100.0 + (i % 5) }
        build_values(closes)
      end

      it "returns nil for values until enough bars have accumulated" do
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:value].first(13)).to all(be_nil)
      end

      it "returns non-nil values after warmup" do
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:value].last).not_to be_nil
      end

      it "returns only non-negative values" do
        result = described_class.call(asset_values: values, period: 14)

        result[:value].compact.each { |v| expect(v).to be >= 0 }
      end
    end

    context "known-vector test" do
      context "when high-low is constant" do
        it "returns ATR equal to true range for a single period" do
          closes = Array.new(10, 100.0)
          highs  = Array.new(10, 105.0)
          lows   = Array.new(10, 95.0)
          values = build_values(closes, highs: highs, lows: lows)

          result = described_class.call(asset_values: values, period: 5)

          result[:value].compact.each { |v| expect(v).to be_within(0.001).of(10.0) }
        end
      end

      it "matches hand-computed Wilder RMA for a known sequence" do
        # TR is always 10 (high-low), so ATR should converge to 10
        closes = Array.new(20, 50.0)
        highs  = Array.new(20, 55.0)
        lows   = Array.new(20, 45.0)
        values = build_values(closes, highs: highs, lows: lows)

        result = described_class.call(asset_values: values, period: 3)

        # seed = (10+10+10)/3 = 10; all subsequent = (10*2 + 10)/3 = 10
        result[:value].compact.each { |v| expect(v).to be_within(0.001).of(10.0) }
      end
    end

    context "extreme cases" do
      context "zero-range bars" do
        it "returns 0 ATR for flat bars with no prev-close gap" do
          closes = Array.new(10, 100.0)
          highs  = Array.new(10, 100.0)
          lows   = Array.new(10, 100.0)
          values = build_values(closes, highs: highs, lows: lows)

          result = described_class.call(asset_values: values, period: 5)

          result[:value].compact.each { |v| expect(v).to be_within(0.001).of(0.0) }
        end
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(28) { |i| 100.0 + i })
        values = build_values([128.0, 129.0, 130.0])

        result = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        expect(result[:value].length).to eq(values.length)
      end

      it "produces non-nil values sooner than without warmup" do
        closes = Array.new(20) { |i| 100.0 + (i % 5) }
        values = build_values(closes)

        without = described_class.call(asset_values: values, period: 14)
        warmup  = build_values(Array.new(28) { |i| 95.0 + i })
        with_w  = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        without_first = without[:value].find_index { |v| !v.nil? }
        with_first    = with_w[:value].find_index { |v| !v.nil? }

        if without_first && with_first
          expect(with_first).to be <= without_first
        else
          expect(with_w[:value].compact).not_to be_empty
        end
      end
    end
  end
end
