# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::FisherTransformCalculatorService do
  def build_values(rows)
    rows.map { |h, l| instance_double(Assets::Value, high: h.to_f, low: l.to_f) }
  end

  describe ".call" do
    context "with insufficient data" do
      it "returns all nils for fewer bars than the period" do
        rows = Array.new(3) { |i| [101.0 + i, 99.0 + i] }
        result = described_class.call(asset_values: build_values(rows), period: 10).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns the same length as asset_values" do
        rows = Array.new(40) { |i| [101.0 + i, 99.0 + i] }
        result = described_class.call(asset_values: build_values(rows), period: 10).fetch(:value)

        expect(result.length).to eq(40)
      end

      it "produces finite, non-NaN values" do
        rows = Array.new(40) { |i| [101.0 + i, 99.0 + i] }
        result = described_class.call(asset_values: build_values(rows), period: 10).fetch(:value)

        expect(result.compact).to be_present.and all(be_finite)
      end
    end

    context "when price range collapses to zero" do
      it "still produces finite values without dividing by zero" do
        rows = Array.new(20) { [100.0, 100.0] }
        result = described_class.call(asset_values: build_values(rows), period: 10).fetch(:value)

        expect(result.compact).to be_present.and all(be_finite)
      end
    end
  end
end
