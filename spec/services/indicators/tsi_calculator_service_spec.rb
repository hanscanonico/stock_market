# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::TsiCalculatorService do
  def build_values(closes)
    closes.map { |c| instance_double(Assets::Value, close: c.to_f) }
  end

  describe ".call" do
    context "with fewer bars than long + short window" do
      it "returns all nils" do
        values = build_values(Array.new(20) { |i| 100.0 + i })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns the same length as asset_values" do
        values = build_values(Array.new(80) { |i| 100.0 + i })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.length).to eq(80)
      end

      it "produces positive values on a steadily rising series" do
        values = build_values(Array.new(80) { |i| 100.0 + i })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.compact.last).to be > 0
      end

      it "produces negative values on a steadily falling series" do
        values = build_values(Array.new(80) { |i| 200.0 - i })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.compact.last).to be < 0
      end

      it "stays within the [-100, 100] range" do
        values = build_values(Array.new(80) { |i| 100.0 + i })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.compact.all? { |v| v.between?(-100.0, 100.0) }).to be true
      end
    end
  end
end
