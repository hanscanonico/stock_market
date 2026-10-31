# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ChandeMomentumOscillatorCalculatorService do
  describe ".call" do
    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double("AssetValue", close: close, date: i.days.ago.to_date)
      end
    end

    context "with insufficient data" do
      it "returns all nils for fewer closes than period + 1" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result).to all(be_nil)
      end

      it "returns an empty array for empty input" do
        result = described_class.call(asset_values: [], period: 14).fetch(:value)

        expect(result).to eq([])
      end
    end

    context "basic correctness" do
      it "returns nil until period+1 closes are available" do
        values = build_values(Array.new(20) { |i| 100 + (i % 3) })
        result = described_class.call(asset_values: values, period: 9).fetch(:value)

        expect(result.first(9)).to all(be_nil)
        expect(result[9]).not_to be_nil
      end

      it "returns values in the -100..100 range" do
        closes = Array.new(30) { |i| 100 + (((i % 5) - 2) * 3) }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        result.compact.each do |cmo|
          expect(cmo).to be_between(-100, 100)
        end
      end

      it "returns the same length as asset_values" do
        values = build_values(Array.new(25) { |i| 50 + i })
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result.length).to eq(values.length)
      end
    end

    context "extreme cases" do
      it "approaches +100 for all-up days" do
        closes = (1..20).map { |i| i * 1.0 }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result.last).to be_within(0.01).of(100.0)
      end

      it "approaches -100 for all-down days" do
        closes = (1..20).map { |i| (21 - i) * 1.0 }
        values = build_values(closes)
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result.last).to be_within(0.01).of(-100.0)
      end

      it "returns 0.0 for flat prices" do
        values = build_values(Array.new(20, 100.0))
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        result.compact.each { |v| expect(v).to eq(0.0) }
      end
    end
  end
end
