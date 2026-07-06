# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::MacdDataBuilderService do
  let(:stock) { build_stubbed(:stock) }
  let(:asset_values) do
    (1..60).map do |i|
      build_stubbed(:stock_value, asset: stock, date: (61 - i).days.ago, close: 100.0 + (i * 0.4))
    end
  end

  describe ".call" do
    context "with period [26]" do
      subject(:result) { described_class.call(asset_values: asset_values, periods: [26]) }

      it "returns 3 datasets" do
        expect(result.length).to eq(3)
      end

      it "includes a histogram dataset with type bar" do
        histogram = result.find { |d| d[:label] == "Histogram" }

        expect(histogram).not_to be_nil
        expect(histogram[:type]).to eq("bar")
      end

      it "all datasets carry pane: macd" do
        expect(result).to all(include(pane: "macd"))
      end

      it "data arrays match the length of asset_values" do
        result.each do |dataset|
          expect(dataset[:data].length).to eq(asset_values.length)
        end
      end

      it "histogram backgroundColor is an array of per-bar colors" do
        histogram = result.find { |d| d[:label] == "Histogram" }

        expect(histogram[:backgroundColor]).to be_an(Array)
        expect(histogram[:backgroundColor].length).to eq(asset_values.length)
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
        (1..34).map { |i| build_stubbed(:stock_value, asset: stock, date: (95 - i).days.ago, close: 85.0 + i) }
      end

      it "data array length still matches asset_values length" do
        result = described_class.call(asset_values: asset_values, periods: [26], warmup_values: warmup_values)

        result.each do |dataset|
          expect(dataset[:data].length).to eq(asset_values.length)
        end
      end
    end
  end
end
