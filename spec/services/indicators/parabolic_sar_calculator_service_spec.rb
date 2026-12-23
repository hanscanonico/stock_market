# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ParabolicSarCalculatorService do
  describe ".call" do
    let(:params) { { step: 0.02, max: 0.2 } }

    def build_values(highs:, lows:)
      highs.zip(lows).map do |h, l|
        instance_double(Assets::Value, high: h.to_f, low: l.to_f)
      end
    end

    context "with insufficient data" do
      it "returns all nils for empty input" do
        result = described_class.call(asset_values: [], params: params).fetch(:value)

        expect(result).to eq([])
      end

      it "returns a single value for a single bar" do
        values = build_values(highs: [105], lows: [95])
        result = described_class.call(asset_values: values, params: params).fetch(:value)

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
        result = described_class.call(asset_values: values, params: params).fetch(:value)

        expect(result.length).to eq(30)
      end

      it "returns numeric values for all bars" do
        result = described_class.call(asset_values: values, params: params).fetch(:value)

        expect(result).to all(be_a(Numeric))
      end
    end

    context "uptrend detection" do
      it "places SAR below price in an uptrend" do
        highs = (1..20).map { |i| 100.0 + i }
        lows  = (1..20).map { |i| 95.0 + i }
        values = build_values(highs: highs, lows: lows)
        result = described_class.call(asset_values: values, params: params).fetch(:value)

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
        result = described_class.call(asset_values: values, params: params).fetch(:value)

        last_sar = result.last
        last_high = highs.last
        expect(last_sar).to be > last_high
      end
    end

    context "with a trend that reverses down and then up" do
      let(:highs) { [102, 104, 106, 108, 110, 109, 103, 101, 102, 103, 100, 97, 99, 106, 108, 110, 111] }
      let(:lows)  { [98, 100, 102, 104, 106, 104, 97, 96, 97, 98, 94, 92, 95, 101, 104, 106, 107] }
      let(:result) { described_class.call(asset_values: build_values(highs: highs, lows: lows), params: params).fetch(:value) }

      it "starts the downtrend at the uptrend's highest high" do
        expect(result[6]).to eq(110.0)
      end

      it "moves the falling stop toward the new lows from that high" do
        expected = [109.74, 109.1904, 108.662784, 108.15627264, 107.3068962816, 106.082344579]

        expect(result[7..12]).to match(expected.map { |value| be_within(1e-6).of(value) })
      end

      it "starts the uptrend at the downtrend's lowest low" do
        expect(result[13]).to eq(92.0)
      end

      it "moves the rising stop toward the new highs from that low" do
        expect(result[14..16]).to match([92.28, 92.9088, 93.934272].map { |value| be_within(1e-6).of(value) })
      end
    end

    context "with a reversal bar that also sets a new extreme" do
      it "starts the downtrend above that bar's high" do
        values = build_values(highs: [102, 104, 106, 108, 110, 112], lows: [98, 100, 102, 104, 106, 95])

        expect(described_class.call(asset_values: values, params: params).fetch(:value).last).to eq(112.0)
      end

      it "starts the uptrend below that bar's low" do
        values = build_values(highs: [102, 104, 106, 108, 110, 109, 103, 101, 102, 103, 100, 97, 107],
                              lows: [98, 100, 102, 104, 106, 104, 97, 96, 97, 98, 94, 92, 90])

        expect(described_class.call(asset_values: values, params: params).fetch(:value).last).to eq(90.0)
      end
    end

    context "with settings outside the range of the formula" do
      let(:values) do
        build_values(highs: [100, 100, 100, 100, 100, 99, 90, 90, 90], lows: [90, 98, 98, 98, 98, 80, 85, 85, 85])
      end

      it "starts the rising and the falling stop at the maximum, for a step above it" do
        result = described_class.call(asset_values: values, params: { step: 0.05, max: 0.02 }).fetch(:value)

        expected = [90.0, 90.0, 90.0, 90.2, 90.396, 100.0, 100.0, 99.6, 99.208]
        expect(result).to match(expected.map { |value| be_within(1e-6).of(value) })
      end

      it "holds the stop still for a negative step or maximum" do
        results = [{ step: -0.02, max: 0.2 }, { step: 0.02, max: -1.0 }].map do |params|
          described_class.call(asset_values: values, params: params).fetch(:value)
        end

        expect(results).to all(eq(([90.0] * 5) + ([100.0] * 4)))
      end
    end

    context "with warmup values" do
      it "returns the same length as asset_values" do
        warmup = build_values(highs: Array.new(10, 105.0), lows: Array.new(10, 95.0))
        values = build_values(highs: Array.new(5, 106.0), lows: Array.new(5, 96.0))

        result = described_class.call(asset_values: values, warmup_values: warmup, params: params).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
