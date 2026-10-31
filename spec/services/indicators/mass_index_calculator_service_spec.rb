# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::MassIndexCalculatorService do
  describe ".call" do
    def build_values(data)
      data.map do |row|
        instance_double(Assets::Value, high: row[:high].to_f, low: row[:low].to_f)
      end
    end

    context "with fewer bars than required" do
      it "returns nils" do
        values = build_values(Array.new(10) { { high: 110, low: 100 } })
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "with enough data" do
      let(:bars) { Array.new(50) { |i| { high: 110.0 + (i % 5), low: 100.0 + (i % 3) } } }

      it "returns the correct number of values" do
        values = build_values(bars)
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.length).to eq(50)
      end

      it "produces valid values near the end of the series" do
        values = build_values(bars)
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.last).to be_a(Float)
        expect(result.last).to be_positive
      end

      it "produces values in a reasonable range" do
        values = build_values(bars)
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result.compact.last).to be_between(0, 100)
      end
    end

    context "with warmup values" do
      it "returns only asset_values length" do
        warmup = build_values(Array.new(43) { { high: 110, low: 100 } })
        values = build_values(Array.new(5) { { high: 112, low: 101 } })

        result = described_class.call(asset_values: values, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
