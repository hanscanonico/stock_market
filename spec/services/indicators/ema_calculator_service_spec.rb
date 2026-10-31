# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::EmaCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double("Assets::Value", close: close, date: i.days.ago.to_date)
      end
    end

    context "basic correctness" do
      it "seeds with SMA then applies iterative formula" do
        # SMA seed at index 2 = 2.0, k = 2/(3+1) = 0.5
        # index 3: 4*0.5 + 2.0*0.5 = 3.0; index 4: 5*0.5 + 3.0*0.5 = 4.0
        values = build_values([1, 2, 3, 4, 5])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result[0]).to be_nil
        expect(result[1]).to be_nil
        expect(result[2]).to be_within(0.001).of(2.0)
        expect(result[3]).to be_within(0.001).of(3.0)
        expect(result[4]).to be_within(0.001).of(4.0)
      end

      it "returns nil for the first period - 1 entries" do
        values = build_values([10, 20, 30, 40])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result[0]).to be_nil
        expect(result[1]).to be_nil
        expect(result[2]).not_to be_nil
      end

      it "output length matches asset_values length" do
        values = build_values([10, 20, 30, 40, 50])
        result = described_class.call(asset_values: values, period: 3).fetch(:value)

        expect(result.length).to eq(5)
      end
    end

    context "with period of 1" do
      it "returns the original close values" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 1).fetch(:value)

        expect(result).to eq([10.0, 20.0, 30.0])
      end
    end

    context "when period is greater than data length" do
      it "returns all nils" do
        values = build_values([10, 20])
        result = described_class.call(asset_values: values, period: 5).fetch(:value)

        expect(result).to eq([nil, nil])
      end
    end

    context "with empty input" do
      it "returns an empty array" do
        result = described_class.call(asset_values: [], period: 20).fetch(:value)

        expect(result).to eq([])
      end
    end

    context "with warmup_values" do
      it "produces a non-nil first value given sufficient warmup" do
        warmup = build_values([10, 20, 30])
        values  = build_values([40, 50])
        result  = described_class.call(asset_values: values, period: 3, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(2)
        expect(result.first).not_to be_nil
      end

      it "returns the same length as asset_values" do
        warmup = build_values([1, 2, 3, 4, 5])
        values  = build_values([6, 7, 8])
        result  = described_class.call(asset_values: values, period: 3, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(values.length)
      end

      it "falls back to nil without sufficient warmup" do
        warmup = build_values([10])
        values  = build_values([20, 30])
        result  = described_class.call(asset_values: values, period: 3, warmup_values: warmup).fetch(:value)

        expect(result.first).to be_nil
        expect(result.last).not_to be_nil
      end

      it "behaves identically to no warmup given an empty warmup array" do
        values = build_values([10, 20, 30, 40])
        expect(described_class.call(asset_values: values, period: 3, warmup_values: []).fetch(:value)).to \
          eq(described_class.call(asset_values: values, period: 3).fetch(:value))
      end
    end
  end
end
