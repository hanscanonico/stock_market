# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::SmaDataBuilderService do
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

      it "does not set hidden on the dataset" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        expect(result.first[:hidden]).to be_nil
      end

      it "sets pointRadius to 0" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        expect(result.first[:pointRadius]).to eq(0)
      end

      it "sets the correct color for the period" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        expect(result.first[:borderColor]).to eq(Indicators::SmaDataBuilderService::SMA_COLORS[20])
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

        labels = result.pluck(:label)
        expect(labels).to contain_exactly("SMA 20", "SMA 50")
      end
    end

    context "with empty periods" do
      it "returns an empty array" do
        result = described_class.call(asset_values: asset_values, periods: [])

        expect(result).to eq([])
      end
    end

    context "with warmup_values" do
      let(:warmup_values) do
        (1..5).map { |i| create(:stock_value, asset: stock, date: (16 - i).days.ago, close: i * 5.0) }
      end

      it "data array length still matches asset_values length" do
        result = described_class.call(asset_values: asset_values, periods: [3], warmup_values: warmup_values)

        expect(result.first[:data].length).to eq(asset_values.length)
      end

      it "produces a non-nil first value given sufficient warmup for the period window" do
        result = described_class.call(asset_values: asset_values, periods: [3], warmup_values: warmup_values)

        expect(result.first[:data].first).not_to be_nil
      end

      it "produces nil first values without warmup for a period larger than the dataset" do
        result = described_class.call(asset_values: asset_values, periods: [15], warmup_values: [])

        expect(result.first[:data].first(4)).to all(be_nil)
      end
    end
  end
end
