# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::IchimokuCalculatorService do
  describe ".call" do
    def build_values(highs:, lows:, closes: nil)
      closes ||= highs.zip(lows).map { |h, l| (h + l) / 2.0 }
      highs.zip(lows, closes).map do |h, l, c|
        instance_double(Assets::Value, high: h.to_f, low: l.to_f, close: c.to_f)
      end
    end

    context "with empty input" do
      it "returns nil-filled hash matching the result shape" do
        result = described_class.call(asset_values: [])

        expect(result.keys).to contain_exactly(:tenkan, :kijun, :senkou_a, :senkou_b, :chikou)
        expect(result[:tenkan]).to eq([])
      end
    end

    context "with small dataset" do
      let(:n) { 10 }
      let(:values) do
        highs  = Array.new(n) { |i| 100.0 + i }
        lows   = Array.new(n) { |i| 95.0 + i }
        build_values(highs: highs, lows: lows)
      end

      it "returns arrays of the correct length" do
        result = described_class.call(asset_values: values)

        expect(result[:tenkan].length).to eq(n)
        expect(result[:kijun].length).to eq(n)
        expect(result[:senkou_a].length).to eq(n)
        expect(result[:senkou_b].length).to eq(n)
        expect(result[:chikou].length).to eq(n)
      end

      it "returns nil for tenkan before tenkan_period bars" do
        result = described_class.call(asset_values: values, params: { tenkan: 9, kijun: 26, senkou_b: 52 })

        expect(result[:tenkan].first(8)).to all(be_nil)
      end
    end

    context "correctness" do
      it "computes tenkan as midpoint of high/low over tenkan period" do
        highs  = [10.0, 12.0, 11.0, 13.0, 15.0, 14.0, 16.0, 17.0, 18.0, 20.0]
        lows   = [8.0,  9.0,  9.0,  10.0, 11.0, 10.0, 12.0, 13.0, 14.0, 15.0]
        values = build_values(highs: highs, lows: lows)

        result = described_class.call(asset_values: values, params: { tenkan: 3, kijun: 3, senkou_b: 5 })

        expected_at_idx_two = (highs[0..2].max + lows[0..2].min) / 2.0
        expect(result[:tenkan][2]).to be_within(0.001).of(expected_at_idx_two)
      end
    end

    context "custom params" do
      it "accepts custom tenkan, kijun, senkou_b" do
        n = 60
        highs = Array.new(n) { |i| 100.0 + i }
        lows  = Array.new(n) { |i| 95.0 + i }
        values = build_values(highs: highs, lows: lows)

        expect do
          described_class.call(asset_values: values, params: { tenkan: 5, kijun: 10, senkou_b: 20 })
        end.not_to raise_error
      end
    end

    context "with warmup values" do
      it "returns the same length as asset_values" do
        n = 5
        warmup = build_values(highs: Array.new(52, 100.0), lows: Array.new(52, 95.0))
        values = build_values(highs: Array.new(n, 102.0), lows: Array.new(n, 97.0))

        result = described_class.call(asset_values: values, warmup_values: warmup)

        expect(result[:tenkan].length).to eq(n)
        expect(result[:kijun].length).to eq(n)
      end
    end
  end
end
