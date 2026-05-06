# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::RsiDataBuilderService do
  let(:stock) { create(:stock) }
  let(:asset_values) do
    (1..20).map do |i|
      create(:stock_value, asset: stock, date: (21 - i).days.ago, close: 100.0 + ((i % 3) * 2))
    end
  end

  describe ".call" do
    context "with a single period" do
      it "returns one dataset" do
        result = described_class.call(asset_values: asset_values, periods: [14])

        expect(result.length).to eq(1)
      end

      it "uses the correct label" do
        result = described_class.call(asset_values: asset_values, periods: [14])

        expect(result.first[:label]).to eq("RSI 14")
      end

      it "sets pointRadius to 0" do
        result = described_class.call(asset_values: asset_values, periods: [14])

        expect(result.first[:pointRadius]).to eq(0)
      end

      it "sets the correct color for the period" do
        result = described_class.call(asset_values: asset_values, periods: [14])

        expect(result.first[:borderColor]).to eq(Indicators::RsiDataBuilderService::RSI_COLORS[14])
      end

      it "returns data array matching input length" do
        result = described_class.call(asset_values: asset_values, periods: [14])

        expect(result.first[:data].length).to eq(asset_values.length)
      end

      it "includes pane: rsi marker" do
        result = described_class.call(asset_values: asset_values, periods: [14])

        expect(result.first[:pane]).to eq("rsi")
      end
    end

    context "with multiple periods" do
      it "returns one dataset per period" do
        result = described_class.call(asset_values: asset_values, periods: [9, 14, 21, 25])

        expect(result.length).to eq(4)
      end

      it "assigns distinct labels to each dataset" do
        result = described_class.call(asset_values: asset_values, periods: [9, 14])

        labels = result.pluck(:label)
        expect(labels).to contain_exactly("RSI 9", "RSI 14")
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
        (1..13).map { |i| create(:stock_value, asset: stock, date: (34 - i).days.ago, close: 95.0 + i) }
      end

      it "data array length still matches asset_values length" do
        result = described_class.call(asset_values: asset_values, periods: [14], warmup_values: warmup_values)

        expect(result.first[:data].length).to eq(asset_values.length)
      end
    end
  end
end
