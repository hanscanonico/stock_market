# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ObvCalculatorService do
  describe ".call" do
    def build_values(data)
      data.map do |row|
        instance_double(Assets::Value, close: row[:close].to_f, volume: row[:volume].to_f)
      end
    end

    context "with empty input" do
      it "returns an empty array" do
        expect(described_class.call(asset_values: []).fetch(:value)).to eq([])
      end
    end

    context "with a single bar" do
      it "returns a zero OBV" do
        values = build_values([{ close: 100, volume: 1000 }])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result).to eq([0.0])
      end
    end

    context "basic directional logic" do
      it "adds volume on up days" do
        values = build_values([
          { close: 100, volume: 1000 },
          { close: 102, volume: 500 }
        ])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result[1]).to eq(500.0)
      end

      it "subtracts volume on down days" do
        values = build_values([
          { close: 100, volume: 1000 },
          { close: 98, volume: 400 }
        ])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result[1]).to eq(-400.0)
      end

      it "keeps OBV unchanged on flat days" do
        values = build_values([
          { close: 100, volume: 1000 },
          { close: 100, volume: 300 }
        ])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result[1]).to eq(0.0)
      end
    end

    context "cumulative behavior" do
      it "accumulates across multiple bars" do
        values = build_values([
          { close: 100, volume: 1000 },
          { close: 102, volume: 500 },
          { close: 101, volume: 200 },
          { close: 103, volume: 300 }
        ])
        result = described_class.call(asset_values: values).fetch(:value)

        expect(result[0]).to eq(0.0)
        expect(result[1]).to eq(500.0)
        expect(result[2]).to eq(300.0)
        expect(result[3]).to eq(600.0)
      end
    end

    context "with warmup values" do
      it "returns only asset_values length" do
        warmup = build_values([{ close: 90, volume: 100 }, { close: 95, volume: 200 }])
        values = build_values([{ close: 100, volume: 1000 }, { close: 102, volume: 500 }])

        result = described_class.call(asset_values: values, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(2)
      end

      it "seeds OBV from warmup trend" do
        warmup = build_values([{ close: 90, volume: 100 }, { close: 95, volume: 200 }])
        values = build_values([{ close: 100, volume: 1000 }])

        result = described_class.call(asset_values: values, warmup_values: warmup).fetch(:value)

        expect(result[0]).to be > 0
      end
    end
  end
end
