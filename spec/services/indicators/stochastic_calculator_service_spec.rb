# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::StochasticCalculatorService do
  describe ".call" do
    def build_values(closes, highs: nil, lows: nil)
      closes.each_with_index.map do |close, i|
        high = highs ? highs[i] : close + 1
        low  = lows  ? lows[i]  : close - 1
        instance_double("Assets::Value", close: close, high: high, low: low,
                                         date: (closes.size - i).days.ago.to_date)
      end
    end

    context "with insufficient data" do
      it "returns nil-filled k and d arrays matching input length for too-few bars" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:k].size).to eq(3)
        expect(result[:d].size).to eq(3)
        expect(result[:k]).to all(be_nil)
        expect(result[:d]).to all(be_nil)
      end

      it "returns empty arrays for empty input" do
        result = described_class.call(asset_values: [], period: 14)

        expect(result[:k]).to eq([])
        expect(result[:d]).to eq([])
      end
    end

    context "basic correctness" do
      let(:values) do
        closes = Array.new(30) { |i| 100.0 + ((i % 5) * 2) }
        build_values(closes)
      end

      it "returns nil for k and d until enough bars have accumulated" do
        result = described_class.call(asset_values: values, period: 14)

        # slow %K needs period + smoothK - 1 = 14 + 2 = 16 bars → first non-nil at index 15
        expect(result[:k].first(15)).to all(be_nil)
        # %D needs period + smoothK + smoothD - 2 = 18 bars → first non-nil at index 17
        expect(result[:d].first(17)).to all(be_nil)
      end

      it "returns non-nil values after warmup" do
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:k].last).not_to be_nil
        expect(result[:d].last).not_to be_nil
      end

      it "keeps %K values in the [0, 100] range" do
        result = described_class.call(asset_values: values, period: 14)

        result[:k].compact.each { |v| expect(v).to be_between(0, 100) }
      end

      it "keeps %D values in the [0, 100] range" do
        result = described_class.call(asset_values: values, period: 14)

        result[:d].compact.each { |v| expect(v).to be_between(0, 100) }
      end
    end

    context "known-vector test (period 3, smoothK 3, smoothD 3)" do
      it "matches hand-computed slow stochastic values" do
        # close always at high → raw %K always 100 → slow %K always 100 → %D always 100
        closes = Array.new(12, 10.0)
        highs  = Array.new(12, 10.0)
        lows   = Array.new(12,  0.0)
        values = build_values(closes, highs: highs, lows: lows)

        result = described_class.call(asset_values: values, period: 3)

        result[:k].compact.each { |v| expect(v).to be_within(0.001).of(100.0) }
        result[:d].compact.each { |v| expect(v).to be_within(0.001).of(100.0) }
      end

      it "returns %D = SMA of slow %K over 3 periods" do
        closes = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12].map(&:to_f)
        highs  = closes.map { |c| c + 2 }
        lows   = closes.map { |c| c - 2 }
        values = build_values(closes, highs: highs, lows: lows)

        result = described_class.call(asset_values: values, period: 3)

        k_vals = result[:k].compact
        d_vals = result[:d].compact
        expect(d_vals).not_to be_empty
        expect(d_vals.first).to be_within(0.01).of(k_vals.first(3).sum / 3.0) if k_vals.size >= 3
      end
    end

    context "extreme cases" do
      context "close always equals the high" do
        it "returns 100 for %K" do
          closes = Array.new(20, 10.0)
          highs  = Array.new(20, 10.0)
          lows   = Array.new(20,  0.0)
          values = build_values(closes, highs: highs, lows: lows)

          result = described_class.call(asset_values: values, period: 5)

          result[:k].compact.each { |v| expect(v).to be_within(0.001).of(100.0) }
        end
      end

      context "high == low (zero-range guard)" do
        it "returns 50 for %K" do
          closes = Array.new(20, 10.0)
          highs  = Array.new(20, 10.0)
          lows   = Array.new(20, 10.0)
          values = build_values(closes, highs: highs, lows: lows)

          result = described_class.call(asset_values: values, period: 5)

          result[:k].compact.each { |v| expect(v).to be_within(0.001).of(50.0) }
        end
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(17) { |i| 100.0 + i })
        values = build_values([117.0, 118.0, 119.0, 120.0, 121.0])

        result = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        expect(result[:k].length).to eq(values.length)
        expect(result[:d].length).to eq(values.length)
      end

      it "produces non-nil values sooner than without warmup" do
        closes = Array.new(25) { |i| 100.0 + (i % 5) }
        values = build_values(closes)

        without = described_class.call(asset_values: values, period: 14)
        warmup  = build_values(Array.new(17) { |i| 95.0 + i })
        with_w  = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        without_first = without[:k].find_index { |v| !v.nil? }
        with_first    = with_w[:k].find_index { |v| !v.nil? }

        if without_first && with_first
          expect(with_first).to be <= without_first
        else
          expect(with_w[:k].compact).not_to be_empty
        end
      end
    end
  end
end
