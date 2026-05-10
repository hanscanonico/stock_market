# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::AdxCalculatorService do
  describe ".call" do
    def build_values(closes, highs: nil, lows: nil)
      closes.each_with_index.map do |close, i|
        high = highs ? highs[i] : close + 2
        low  = lows  ? lows[i]  : close - 2
        instance_double(Assets::Value, close: close, high: high, low: low)
      end
    end

    context "with insufficient data" do
      it "returns nil-filled arrays matching input length" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:adx].size).to eq(3)
        expect(result[:adx]).to all(be_nil)
        expect(result[:plus_di]).to all(be_nil)
        expect(result[:minus_di]).to all(be_nil)
      end

      it "returns empty arrays for empty input" do
        result = described_class.call(asset_values: [], period: 14)

        expect(result[:adx]).to eq([])
        expect(result[:plus_di]).to eq([])
        expect(result[:minus_di]).to eq([])
      end
    end

    context "basic correctness" do
      let(:values) do
        closes = Array.new(60) { |i| 100.0 + (i % 5) }
        build_values(closes)
      end

      it "returns nil for adx before double warmup completes" do
        result = described_class.call(asset_values: values, period: 14)

        # first valid ADX is at index 2*period - 2 = 26
        expect(result[:adx].first(26)).to all(be_nil)
      end

      it "returns non-nil adx after double warmup" do
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:adx].last).not_to be_nil
      end

      it "returns adx values between 0 and 100" do
        result = described_class.call(asset_values: values, period: 14)

        result[:adx].compact.each { |v| expect(v).to be_between(0, 100) }
      end

      it "returns plus_di and minus_di values between 0 and 100" do
        result = described_class.call(asset_values: values, period: 14)

        result[:plus_di].compact.each  { |v| expect(v).to be_between(0, 100) }
        result[:minus_di].compact.each { |v| expect(v).to be_between(0, 100) }
      end
    end

    context "known-vector test" do
      it "returns consistent +DI, -DI, ADX for a constant true range" do
        # All bars with fixed range: TR=10, +DM=0, -DM=0 → +DI=-DI=0, DX=0, ADX=0
        closes = Array.new(30, 100.0)
        highs  = Array.new(30, 105.0)
        lows   = Array.new(30, 95.0)
        values = build_values(closes, highs: highs, lows: lows)

        result = described_class.call(asset_values: values, period: 5)

        result[:plus_di].compact.each  { |v| expect(v).to be_within(0.001).of(0.0) }
        result[:minus_di].compact.each { |v| expect(v).to be_within(0.001).of(0.0) }
      end

      it "returns high +DI and low -DI for a consistently trending up market" do
        # Highs always rising, lows always rising → strong uptrend
        closes = (1..40).map { |i| 100.0 + i }
        highs  = (1..40).map { |i| 103.0 + i }
        lows   = (1..40).map { |i| 97.0 + i }
        values = build_values(closes, highs: highs, lows: lows)

        result = described_class.call(asset_values: values, period: 5)

        last_plus  = result[:plus_di].compact.last
        last_minus = result[:minus_di].compact.last

        expect(last_plus).to be > last_minus
        expect(last_plus).to be > 10
      end
    end

    context "flat market edge case" do
      context "with zero TR (all bars identical)" do
        it "does not raise an error" do
          closes = Array.new(30, 100.0)
          highs  = Array.new(30, 100.0)
          lows   = Array.new(30, 100.0)
          values = build_values(closes, highs: highs, lows: lows)

          expect do
            described_class.call(asset_values: values, period: 5)
          end.not_to raise_error
        end

        it "returns nil for +DI and -DI" do
          closes = Array.new(20, 100.0)
          highs  = Array.new(20, 100.0)
          lows   = Array.new(20, 100.0)
          values = build_values(closes, highs: highs, lows: lows)

          result = described_class.call(asset_values: values, period: 5)

          expect(result[:plus_di]).to all(be_nil)
          expect(result[:minus_di]).to all(be_nil)
        end
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(56) { |i| 100.0 + i })
        values = build_values([156.0, 157.0, 158.0])

        result = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        expect(result[:adx].length).to eq(values.length)
        expect(result[:plus_di].length).to eq(values.length)
        expect(result[:minus_di].length).to eq(values.length)
      end

      it "produces non-nil adx values sooner than without warmup" do
        closes = Array.new(40) { |i| 100.0 + (i % 5) }
        values = build_values(closes)

        without = described_class.call(asset_values: values, period: 14)

        warmup    = build_values(Array.new(56) { |i| 95.0 + i })
        with_warm = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        without_first = without[:adx].find_index { |v| !v.nil? }
        with_first    = with_warm[:adx].find_index { |v| !v.nil? }

        if without_first && with_first
          expect(with_first).to be <= without_first
        else
          expect(with_warm[:adx].compact).not_to be_empty
        end
      end
    end
  end
end
