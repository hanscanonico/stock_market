# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::UltimateOscillatorCalculatorService do
  def build_values(rows)
    rows.map { |h, l, c| instance_double(Assets::Value, high: h.to_f, low: l.to_f, close: c.to_f) }
  end

  describe ".call" do
    context "with insufficient data" do
      it "returns all nils for fewer bars than LONG + 1" do
        rows = Array.new(20) { |i| [101.0 + i, 99.0 + i, 100.0 + i] }
        result = described_class.call(asset_values: build_values(rows)).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      let(:rows) { Array.new(50) { |i| [101.0 + i, 99.0 + i, 100.0 + i] } }

      it "returns the same length as asset_values" do
        result = described_class.call(asset_values: build_values(rows)).fetch(:value)

        expect(result.length).to eq(50)
      end

      it "produces values within [0, 100]" do
        result = described_class.call(asset_values: build_values(rows)).fetch(:value)

        expect(result.compact.all? { |v| v.between?(0.0, 100.0) }).to be true
      end
    end
  end
end
