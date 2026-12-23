# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::AroonCalculatorService do
  describe ".call" do
    def build_values(highs, lows)
      highs.each_with_index.map do |high, i|
        instance_double(Assets::Value, high: high.to_f, low: lows[i].to_f)
      end
    end

    context "with insufficient data" do
      it "returns nil-filled up and down arrays" do
        values = build_values([10], [5])
        result = described_class.call(asset_values: values, period: 25)

        expect(result[:up]).to all(be_nil)
        expect(result[:down]).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns up and down arrays of the same size as asset_values" do
        highs = Array.new(30) { |i| 100 + (i % 5) }
        lows  = Array.new(30) { |i| 90 + (i % 5) }
        values = build_values(highs, lows)
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:up].size).to eq(30)
        expect(result[:down].size).to eq(30)
      end

      it "returns values in 0..100 range once data is sufficient" do
        highs = Array.new(30) { |i| 100 + (i % 7) }
        lows  = Array.new(30) { |i| 90 + (i % 7) }
        values = build_values(highs, lows)
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:up].compact).to be_present.and all(be_between(0, 100))
        expect(result[:down].compact).to be_present.and all(be_between(0, 100))
      end
    end

    context "known-vector test" do
      context "highest high is at the most recent bar" do
        it "returns 100 for Aroon Up" do
          # Period=3: window is [i-3..i]; highest high at index 3 (last) → high_idx = 3 → up = 100*3/3 = 100
          values = build_values([5.0, 6.0, 7.0, 10.0], [4.0, 5.0, 6.0, 9.0])
          result = described_class.call(asset_values: values, period: 3)

          expect(result[:up].last).to be_within(0.01).of(100.0)
        end
      end

      context "lowest low was at the oldest bar in the window" do
        it "returns 0 for Aroon Down" do
          # Period=3: window [0..3], lowest low at index 0 → down_idx = 0 → down = 100*0/3 = 0
          values = build_values([10.0, 9.0, 9.0, 9.0], [1.0, 5.0, 5.0, 5.0])
          result = described_class.call(asset_values: values, period: 3)

          expect(result[:down].last).to be_within(0.01).of(0.0)
        end
      end
    end

    context "with the extreme shared by two bars" do
      let(:period) { 3 }

      context "with today matching the period's oldest high" do
        it "returns 100 for Aroon Up" do
          values = build_values([10.0, 8.0, 8.0, 10.0], [5.0, 6.0, 6.0, 7.0])
          result = described_class.call(asset_values: values, period: period)

          expect(result[:up].last).to be_within(0.01).of(100.0)
        end
      end

      context "with today matching the period's oldest low" do
        it "returns 100 for Aroon Down" do
          values = build_values([9.0, 9.0, 9.0, 9.0], [5.0, 6.0, 6.0, 5.0])
          result = described_class.call(asset_values: values, period: period)

          expect(result[:down].last).to be_within(0.01).of(100.0)
        end
      end

      context "with the highest high on the two oldest bars" do
        it "dates Aroon Up from the more recent of them" do
          values = build_values([10.0, 10.0, 8.0, 7.0], [5.0, 5.5, 6.0, 6.5])
          result = described_class.call(asset_values: values, period: period)

          expect(result[:up].last).to be_within(0.01).of(100.0 / 3)
        end
      end

      context "with the lowest low on the two oldest bars" do
        it "dates Aroon Down from the more recent of them" do
          values = build_values([9.0, 8.5, 8.0, 7.5], [5.0, 5.0, 6.0, 7.0])
          result = described_class.call(asset_values: values, period: period)

          expect(result[:down].last).to be_within(0.01).of(100.0 / 3)
        end
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(25, 100.0), Array.new(25, 90.0))
        values = build_values([101.0, 102.0], [91.0, 92.0])
        result = described_class.call(asset_values: values, period: 25, warmup_values: warmup)

        expect(result[:up].length).to eq(2)
        expect(result[:down].length).to eq(2)
      end
    end
  end
end
