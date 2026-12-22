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

        expect(result[:adx].compact).to all(be_between(0, 100))
      end

      it "returns plus_di and minus_di values between 0 and 100" do
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:plus_di].compact).to all(be_between(0, 100))
        expect(result[:minus_di].compact).to all(be_between(0, 100))
      end
    end

    context "known-vector test" do
      # Smoothed at bar 6: true range 371/81, +DM 47/27, -DM 26/81. DX of bars 3 to 6: 1/2, 13/17, 17/43, 115/167.
      it "gives the figures worked out by hand for a rise with pauses" do
        result = described_class.call(asset_values: build_values([100, 103, 102, 105, 104, 107]), period: 3)

        expect(result.transform_values(&:last))
          .to match(plus_di: be_within(0.001).of(38.005), minus_di: be_within(0.001).of(7.008),
                    adx: be_within(0.001).of(59.844))
      end

      it "reads a steady fall as a trend as strong as a steady rise" do
        fall, rise = [100.downto(91), 100.upto(109)].map do |closes|
          described_class.call(asset_values: build_values(closes.to_a), period: 3).transform_values(&:last)
        end

        expect(fall).to include(adx: 100.0, plus_di: 0.0)
        expect(rise).to eq(adx: 100.0, plus_di: fall[:minus_di], minus_di: 0.0)
      end

      it "gives +DI and -DI of 0 and no ADX for bars without a direction" do
        closes = Array.new(30, 100.0)
        highs  = Array.new(30, 105.0)
        lows   = Array.new(30, 95.0)
        values = build_values(closes, highs: highs, lows: lows)

        result = described_class.call(asset_values: values, period: 5)

        expect(result[:plus_di].compact).to all(be_within(0.001).of(0.0))
        expect(result[:minus_di].compact).to all(be_within(0.001).of(0.0))
        expect(result[:adx]).to all(be_nil)
      end

      it "returns high +DI and low -DI for a consistently trending up market" do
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
