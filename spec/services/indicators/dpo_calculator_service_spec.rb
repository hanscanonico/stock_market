# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::DpoCalculatorService do
  def build_values(closes)
    closes.map { |c| instance_double(Assets::Value, close: c.to_f) }
  end

  describe ".call" do
    context "with insufficient data" do
      it "returns all nils for fewer bars than period + shift" do
        values = build_values([1, 2, 3, 4, 5])
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns the same length as asset_values" do
        values = build_values(Array.new(50) { |i| 100.0 + i })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.length).to eq(50)
      end

      it "returns zero on a perfectly flat series" do
        values = build_values([100.0] * 50)
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.compact).to be_present.and all(be_within(0.0001).of(0.0))
      end
    end
  end
end
