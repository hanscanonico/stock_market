# frozen_string_literal: true

require "rails_helper"

RSpec.describe ChartDataBuilder do
  let(:stock) { create(:stock, name: "Apple Inc.", symbol: "AAPL") }
  let(:asset_values) do
    [
      create(:stock_value, asset: stock, date: 3.days.ago, close: 150.0),
      create(:stock_value, asset: stock, date: 2.days.ago, close: 151.0),
      create(:stock_value, asset: stock, date: 1.day.ago, close: 152.0)
    ]
  end

  describe "#call" do
    context "without comparison stock" do
      it "builds chart data with single dataset" do
        result = described_class.new(
          asset: stock,
          asset_values: asset_values
        ).call

        expect(result).to be_a(Hash)
        expect(result[:labels]).to eq(asset_values.map { |v| v.date.strftime("%Y-%m-%d") })
        expect(result[:datasets].length).to eq(1)
        expect(result[:datasets].first[:label]).to eq("Apple Inc.")
        expect(result[:datasets].first[:data]).to eq([150.0, 151.0, 152.0])
      end
    end

    context "with comparison stock" do
      let(:comparison_stock) { create(:stock, name: "Microsoft Corp.", symbol: "MSFT") }
      let(:comparison_stock_values) do
        [
          create(:stock_value, asset: comparison_stock, date: 3.days.ago, close: 300.0),
          create(:stock_value, asset: comparison_stock, date: 2.days.ago, close: 301.0),
          create(:stock_value, asset: comparison_stock, date: 1.day.ago, close: 302.0)
        ]
      end

      it "builds chart data with two datasets" do
        result = described_class.new(
          asset: stock,
          asset_values: asset_values,
          comparison_asset: comparison_stock,
          comparison_asset_values: comparison_stock_values
        ).call

        expect(result).to be_a(Hash)
        expect(result[:labels].length).to eq(3)
        expect(result[:datasets].length).to eq(2)
        expect(result[:datasets].first[:label]).to eq("Apple Inc.")
        expect(result[:datasets].second[:label]).to eq("Microsoft Corp.")
      end

      it "only includes dates where both stocks have values" do
        # Create stock values with different dates
        main_values = [
          create(:stock_value, asset: stock, date: 3.days.ago, close: 150.0),
          create(:stock_value, asset: stock, date: 2.days.ago, close: 151.0),
          create(:stock_value, asset: stock, date: 1.day.ago, close: 152.0)
        ]
        comparison_values = [
          create(:stock_value, asset: comparison_stock, date: 2.days.ago, close: 301.0),
          create(:stock_value, asset: comparison_stock, date: 1.day.ago, close: 302.0)
        ]

        result = described_class.new(
          asset: stock,
          asset_values: main_values,
          comparison_asset: comparison_stock,
          comparison_asset_values: comparison_values
        ).call

        expect(result[:labels].length).to eq(2)
        expect(result[:labels]).to eq([2.days.ago.to_date.strftime("%Y-%m-%d"),
                                       1.day.ago.to_date.strftime("%Y-%m-%d")])
        expect(result[:datasets].first[:data]).to eq([151.0, 152.0])
        expect(result[:datasets].second[:data]).to eq([301.0, 302.0])
      end
    end

    context "when comparison stock is nil" do
      it "builds single stock chart data" do
        result = described_class.new(
          asset: stock,
          asset_values: asset_values,
          comparison_asset: nil,
          comparison_asset_values: nil
        ).call

        expect(result[:datasets].length).to eq(1)
      end
    end

    context "when comparison stock values are empty" do
      let(:comparison_stock) { create(:stock, name: "Microsoft Corp.", symbol: "MSFT") }

      it "builds single stock chart data" do
        result = described_class.new(
          asset: stock,
          asset_values: asset_values,
          comparison_asset: comparison_stock,
          comparison_asset_values: []
        ).call

        expect(result[:datasets].length).to eq(1)
      end
    end
  end
end
