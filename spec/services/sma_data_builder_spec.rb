# frozen_string_literal: true

require "rails_helper"

RSpec.describe SmaDataBuilder do
  let(:stock) { create(:stock) }
  let(:asset_values) do
    (1..10).map do |i|
      create(:stock_value, asset: stock, date: (11 - i).days.ago, close: i * 10.0)
    end
  end

  describe ".call" do
    context "with a single period" do
      it "returns one dataset" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        expect(result.length).to eq(1)
      end

      it "uses the correct label" do
        result = described_class.call(asset_values: asset_values, periods: [50])

        expect(result.first[:label]).to eq("SMA 50")
      end

      it "sets hidden to true by default" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        expect(result.first[:hidden]).to be(true)
      end

      it "sets pointRadius to 0" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        expect(result.first[:pointRadius]).to eq(0)
      end

      it "sets the correct color for the period" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        expect(result.first[:borderColor]).to eq(SmaDataBuilder::SMA_COLORS[20])
      end

      it "returns data array matching input length" do
        result = described_class.call(asset_values: asset_values, periods: [3])

        expect(result.first[:data].length).to eq(asset_values.length)
      end
    end

    context "with multiple periods" do
      it "returns one dataset per period" do
        result = described_class.call(asset_values: asset_values, periods: [20, 50, 100, 200])

        expect(result.length).to eq(4)
      end

      it "assigns distinct labels to each dataset" do
        result = described_class.call(asset_values: asset_values, periods: [20, 50])

        labels = result.map { |d| d[:label] }
        expect(labels).to contain_exactly("SMA 20", "SMA 50")
      end
    end

    context "with empty periods" do
      it "returns an empty array" do
        result = described_class.call(asset_values: asset_values, periods: [])

        expect(result).to eq([])
      end
    end
  end
end
