# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::RsiCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double("Assets::Value", close: close, date: i.days.ago.to_date)
      end
    end

    context "with insufficient data" do
      it "returns all nils for fewer closes than period + 1" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 14)

        expect(result).to all(be_nil)
      end

      it "returns an empty array for empty input" do
        result = described_class.call(asset_values: [], period: 14)

        expect(result).to eq([])
      end
    end

    context "basic correctness" do
      it "returns nil until period closes are available, then a value" do
        values = build_values([10, 12, 11, 13, 15, 14, 16, 17, 15, 18, 19, 20, 18, 21, 22])
        result = described_class.call(asset_values: values, period: 14)

        expect(result.first(14)).to all(be_nil)
        expect(result.last).not_to be_nil
      end

      it "returns values in the 0-100 range" do
        closes = Array.new(30) { |i| 100 + ((i % 3) * 5) }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 14)

        result.compact.each do |rsi|
          expect(rsi).to be_between(0, 100)
        end
      end
    end

    context "known-vector test (RSI 3 on small series)" do
      it "matches hand-computed Wilder RSI for a 7-value series" do
        # closes: 10, 12, 11, 13, 15, 14, 16
        # diffs:     +2, -1, +2, +2, -1, +2
        # seed (first 3 diffs): gains=[2,0,2] avg=4/3, losses=[0,1,0] avg=1/3
        # RSI at index 3 = 100 - 100/(1+4/1) = 80.0
        values = build_values([10, 12, 11, 13, 15, 14, 16])
        result = described_class.call(asset_values: values, period: 3)

        expect(result[3]).to be_within(0.01).of(80.0)
      end
    end

    context "extreme cases" do
      it "approaches 100 for all-up days" do
        closes = (1..20).map { |i| i * 1.0 }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 14)

        expect(result.last).to be > 99.0
      end

      it "approaches 0 for all-down days" do
        closes = (1..20).map { |i| (21 - i) * 1.0 }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 14)

        expect(result.last).to be < 1.0
      end

      it "returns nil for flat prices (no gains, no losses)" do
        values = build_values(Array.new(20, 100.0))
        result = described_class.call(asset_values: values, period: 14)

        expect(result.compact).to be_empty
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(13) { |i| 100 + i })
        values = build_values([113, 115, 112, 116, 118])
        result = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        expect(result.length).to eq(values.length)
      end

      it "produces a non-nil value sooner than without warmup" do
        closes = Array.new(20) { |i| 100 + ((i % 3) * 2) }
        values = build_values(closes)

        without_warmup = described_class.call(asset_values: values, period: 14)
        warmup = build_values(Array.new(13) { |i| 95 + i })
        with_warmup = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        expect(with_warmup.find_index { |v| !v.nil? }).to be < without_warmup.find_index { |v| !v.nil? }
      end

      it "uses warmup diffs for seeding the initial average" do
        # 14 warmup closes + 2 actual = 16 closes, 15 diffs; first RSI at all_closes[14] = actual[0]
        warmup = build_values([100, 102, 104, 106, 108, 110, 112, 114, 116, 118, 120, 122, 124, 126])
        values = build_values([128, 130])
        result = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        expect(result.first).not_to be_nil
        expect(result.first).to be_within(0.1).of(100.0)
      end
    end
  end
end
