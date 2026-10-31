# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::AdlCalculatorService do
  describe ".call" do
    def build_values(data)
      data.map do |row|
        instance_double(
          Assets::Value,
          high: row[:high].to_f, low: row[:low].to_f,
          close: row[:close].to_f, volume: row[:volume].to_f
        )
      end
    end

    context "with empty input" do
      it "returns an empty array" do
        expect(described_class.call(asset_values: []).fetch(:value)).to eq([])
      end
    end

    context "with high equal to low" do
      it "contributes zero to ADL (avoids division by zero)" do
        values = build_values([{ high: 100, low: 100, close: 100, volume: 1000 }])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result).to eq([0.0])
      end
    end

    context "basic CLV calculation" do
      context "close at high" do
        it "adds full volume" do
          values = build_values([{ high: 110, low: 100, close: 110, volume: 500 }])
          result = described_class.call(asset_values: values).fetch(:value)

          expect(result.first).to be_within(0.01).of(500.0)
        end
      end

      context "close at low" do
        it "subtracts full volume" do
          values = build_values([{ high: 110, low: 100, close: 100, volume: 500 }])
          result = described_class.call(asset_values: values).fetch(:value)

          expect(result.first).to be_within(0.01).of(-500.0)
        end
      end

      context "close at midpoint" do
        it "contributes zero" do
          values = build_values([{ high: 110, low: 100, close: 105, volume: 500 }])
          result = described_class.call(asset_values: values).fetch(:value)

          expect(result.first).to be_within(0.01).of(0.0)
        end
      end
    end

    context "cumulative behavior" do
      it "accumulates across multiple bars" do
        values = build_values([
          { high: 110, low: 100, close: 110, volume: 1000 },
          { high: 110, low: 100, close: 100, volume: 500 }
        ])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result[0]).to be_within(0.01).of(1000.0)
        expect(result[1]).to be_within(0.01).of(500.0)
      end
    end

    context "with warmup values" do
      it "returns only asset_values length" do
        warmup = build_values([{ high: 105, low: 95, close: 102, volume: 200 }])
        values = build_values([{ high: 110, low: 100, close: 108, volume: 1000 }])

        result = described_class.call(asset_values: values, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(1)
      end

      it "seeds the cumulative sum from warmup bars" do
        warmup = build_values([{ high: 110, low: 100, close: 110, volume: 1000 }])
        values = build_values([{ high: 110, low: 100, close: 110, volume: 500 }])

        result = described_class.call(asset_values: values, warmup_values: warmup).fetch(:value)

        expect(result.first).to be_within(0.01).of(1500.0)
      end
    end
  end
end
