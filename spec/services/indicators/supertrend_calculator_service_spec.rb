# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::SupertrendCalculatorService do
  describe ".call" do
    def build_values(data)
      data.map do |row|
        instance_double(Assets::Value,
                        high: row[:high].to_f,
                        low: row[:low].to_f,
                        close: row[:close].to_f)
      end
    end

    def uniform_bar(price, spread = 2)
      { high: price + spread, low: price - spread, close: price }
    end

    context "with insufficient data" do
      it "returns all nils for fewer bars than atr_period" do
        values = build_values(Array.new(5) { uniform_bar(100) })
        result = described_class.call(asset_values: values, params: { atr_period: 10, multiplier: 3.0 }).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      let(:params) { { atr_period: 5, multiplier: 2.0 } }

      it "returns the same length as asset_values" do
        values = build_values(Array.new(20) { uniform_bar(100) })
        result = described_class.call(asset_values: values, params: params).fetch(:value)

        expect(result.length).to eq(20)
      end

      it "returns non-nil values once enough data is available" do
        values = build_values(Array.new(20) { uniform_bar(100) })
        result = described_class.call(asset_values: values, params: params).fetch(:value)

        expect(result.compact).not_to be_empty
      end

      it "places supertrend below a strongly rising price series" do
        closes = (1..25).map { |i| 100.0 + (i * 2) }
        data = closes.map { |c| uniform_bar(c) }
        values = build_values(data)
        result = described_class.call(asset_values: values, params: params).fetch(:value)

        last = result.compact.last
        expect(last).to be < closes.last
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(10) { uniform_bar(100) })
        values = build_values(Array.new(5) { uniform_bar(102) })
        result = described_class.call(asset_values: values, warmup_values: warmup, params: { atr_period: 5, multiplier: 3.0 }).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
