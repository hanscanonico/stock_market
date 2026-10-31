# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::CciCalculatorService do
  describe ".call" do
    def build_values(data)
      data.map do |row|
        instance_double(Assets::Value,
                        high: row[:high].to_f,
                        low: row[:low].to_f,
                        close: row[:close].to_f)
      end
    end

    def uniform_bar(price)
      { high: price + 1, low: price - 1, close: price }
    end

    context "with insufficient data" do
      it "returns all nils for fewer bars than period" do
        values = build_values(Array.new(3) { uniform_bar(100) })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result).to all(be_nil)
      end

      it "returns an empty array for empty input" do
        result = described_class.call(asset_values: [], period: 20).fetch(:value)

        expect(result).to eq([])
      end
    end

    context "basic correctness" do
      let(:values) do
        data = Array.new(30) { |i| uniform_bar(100.0 + (i % 5)) }
        build_values(data)
      end

      it "returns nil before period bars are available" do
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.first(19)).to all(be_nil)
      end

      it "returns non-nil values after period bars" do
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.last).not_to be_nil
      end

      it "does not raise an error" do
        expect { described_class.call(asset_values: values, period: 20).fetch(:value) }.not_to raise_error
      end
    end

    context "known-vector test (CCI on constant price)" do
      context "with mean deviation of zero (all prices identical)" do
        it "returns no non-nil values" do
          values = build_values(Array.new(25) { uniform_bar(100.0) })
          result = described_class.call(asset_values: values, period: 20).fetch(:value)

          expect(result.compact).to be_empty
        end
      end
    end

    context "overbought / oversold behavior" do
      it "returns a high positive value for a strongly rising market" do
        closes = (1..30).map { |i| 100.0 + (i * 2) }
        values = build_values(closes.map { |c| uniform_bar(c) })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.compact.last).to be > 50
      end

      it "returns a negative value for a strongly falling market" do
        closes = (1..30).map { |i| 200.0 - (i * 2) }
        values = build_values(closes.map { |c| uniform_bar(c) })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.compact.last).to be < -50
      end
    end

    context "with warmup values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(20) { uniform_bar(100.0) })
        values = build_values(Array.new(5) { uniform_bar(105.0) })

        result = described_class.call(asset_values: values, period: 20, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
