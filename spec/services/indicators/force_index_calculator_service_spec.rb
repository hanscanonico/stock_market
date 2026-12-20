# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ForceIndexCalculatorService do
  describe ".call" do
    def build_values(data)
      data.map do |row|
        instance_double(Assets::Value, close: row[:close].to_f, volume: row[:volume].to_f)
      end
    end

    context "with insufficient data (single bar)" do
      it "returns an array of nils" do
        values = build_values([{ close: 100, volume: 1000 }])
        result = described_class.call(asset_values: values, period: 13).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "with enough data for one EMA period" do
      it "returns non-nil values after warmup" do
        data = Array.new(20) { |i| { close: 100.0 + i, volume: 1_000_000 } }
        values = build_values(data)

        result = described_class.call(asset_values: values, period: 13).fetch(:value)

        expect(result.compact).not_to be_empty
      end
    end

    context "directional behavior" do
      context "with rising closes and high volume" do
        it "produces positive values" do
          data = Array.new(15) { |i| { close: 100.0 + i, volume: 1_000_000 } }
          values = build_values(data)

          result = described_class.call(asset_values: values, period: 13).fetch(:value)

          expect(result.compact.last).to be_positive
        end
      end

      context "with falling closes and high volume" do
        it "produces negative values" do
          data = Array.new(15) { |i| { close: 200.0 - i, volume: 1_000_000 } }
          values = build_values(data)

          result = described_class.call(asset_values: values, period: 13).fetch(:value)

          expect(result.compact.last).to be_negative
        end
      end
    end

    context "with warmup values" do
      it "returns only asset_values length" do
        warmup = build_values(Array.new(13) { { close: 100.0, volume: 500_000 } })
        values = build_values([{ close: 105.0, volume: 1_000_000 }, { close: 110.0, volume: 1_000_000 }])

        result = described_class.call(asset_values: values, period: 13, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(2)
      end
    end
  end
end
