# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::BollingerBandsDataBuilderService do
  let(:stock) { create(:stock) }
  let(:asset_values) do
    (1..30).map do |i|
      create(:stock_value, asset: stock, date: (31 - i).days.ago, close: i * 10.0)
    end
  end

  describe ".call" do
    context "with a single period" do
      it "returns three datasets" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        expect(result.length).to eq(3)
      end

      it "labels the datasets correctly" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        labels = result.pluck(:label)
        expect(labels).to contain_exactly("BB Upper 20", "BB Middle 20", "BB Lower 20")
      end

      it "sets pointRadius to 0" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        result.each { |ds| expect(ds[:pointRadius]).to eq(0) }
      end

      it "sets borderWidth to 1.5" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        result.each { |ds| expect(ds[:borderWidth]).to eq(1.5) }
      end

      it "applies dashed border to upper and lower bands" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        upper  = result.find { |ds| ds[:label].start_with?("BB Upper") }
        middle = result.find { |ds| ds[:label].start_with?("BB Middle") }
        lower  = result.find { |ds| ds[:label].start_with?("BB Lower") }

        expect(upper[:borderDash]).to eq([4, 4])
        expect(middle[:borderDash]).to eq([])
        expect(lower[:borderDash]).to eq([4, 4])
      end

      it "returns data arrays matching input length" do
        result = described_class.call(asset_values: asset_values, periods: [20])

        result.each { |ds| expect(ds[:data].length).to eq(asset_values.length) }
      end
    end

    context "with multiple periods" do
      it "returns three datasets per period" do
        result = described_class.call(asset_values: asset_values, periods: [10, 20])

        expect(result.length).to eq(6)
      end

      it "assigns distinct labels for each period" do
        result = described_class.call(asset_values: asset_values, periods: [10, 20])

        labels = result.pluck(:label)
        expect(labels).to include("BB Upper 10", "BB Middle 10", "BB Lower 10",
                                  "BB Upper 20", "BB Middle 20", "BB Lower 20")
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
        (1..10).map { |i| create(:stock_value, asset: stock, date: (41 - i).days.ago, close: i * 5.0) }
      end

      it "data array length still matches asset_values length" do
        result = described_class.call(asset_values: asset_values, periods: [20], warmup_values: warmup_values)

        result.each { |ds| expect(ds[:data].length).to eq(asset_values.length) }
      end
    end
  end
end
