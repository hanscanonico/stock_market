# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::DataBuilderService do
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

      context "with an upward trend" do
        it "colors the line emerald" do
          result = described_class.new(asset: stock, asset_values: asset_values).call

          expect(result[:datasets].first[:borderColor]).to eq(Charts::OptionsBuilderService::EMERALD)
        end
      end

      context "with a last price equal to the first" do
        it "colors the line emerald" do
          flat = [150.0, 140.0, 150.0].map.with_index { |close, day| build(:stock_value, asset: stock, date: Date.new(2026, 1, 5) + day, close: close) }
          result = described_class.call(asset: stock, asset_values: flat)

          expect(result[:datasets].first[:borderColor]).to eq(Charts::OptionsBuilderService::EMERALD)
        end
      end

      it "gives candles that hold the open and the close of their day, whatever its range says" do
        odd = build(:stock_value, asset: stock, date: Date.new(2026, 1, 5), open: 10, high: 11, low: 10.5, close: 12)

        expect(described_class.call(asset: stock, asset_values: [odd], candles: true)[:datasets].sole[:candles]).to eq([[10.0, 10.0, 12.0]])
      end

      it "gives the colors of a rise and of a fall, for a live price that goes on from these closes" do
        expect(described_class.call(asset: stock, asset_values: asset_values)[:datasets].sole[:trends])
          .to eq(rising: { borderColor: "rgb(14, 92, 58)", backgroundColor: "rgba(14, 92, 58, 0.18)" },
                 falling: { borderColor: "rgb(169, 50, 38)", backgroundColor: "rgba(169, 50, 38, 0.18)" })
      end

      it "circles each day of a short period, and draws a longer one as a plain line" do
        radii = [10, 11].map do |days|
          values = Array.new(days) { |day| build_stubbed(:stock_value, asset: stock, date: Date.new(2026, 1, 1) + day, close: 100) }
          described_class.call(asset: stock, asset_values: values)[:datasets].sole[:pointRadius]
        end

        expect(radii).to eq([3, nil])
      end

      it "colors a line of one day, or of none, emerald", :aggregate_failures do
        [asset_values.first(1), []].each do |few|
          expect(described_class.call(asset: stock, asset_values: few)[:datasets].sole).to include(borderColor: "rgb(14, 92, 58)", backgroundColor: "rgba(14, 92, 58, 0.18)")
        end
      end

      context "with a downward trend" do
        let(:asset_values) do
          [
            create(:stock_value, asset: stock, date: 3.days.ago, close: 152.0),
            create(:stock_value, asset: stock, date: 2.days.ago, close: 151.0),
            create(:stock_value, asset: stock, date: 1.day.ago, close: 150.0)
          ]
        end

        it "colors the line terracotta" do
          result = described_class.new(asset: stock, asset_values: asset_values).call

          expect(result[:datasets].first[:borderColor]).to eq(Charts::OptionsBuilderService::TERRACOTTA)
        end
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

      it "draws the instrument in emerald and the other in azure, both falling, each under its symbol", :aggregate_failures do
        falls = [100.0, 90.0].map.with_index { |close, day| build(:stock_value, asset: stock, date: Date.new(2026, 1, 5) + day, close: close) }
        result = described_class.call(asset: stock, asset_values: falls, comparison_asset: comparison_stock, comparison_asset_values: falls)

        expect(result[:datasets].map { |line| line.values_at(:borderColor, :backgroundColor) })
          .to eq([["rgb(14, 92, 58)", "rgba(14, 92, 58, 0.18)"], ["rgb(53, 114, 198)", "rgba(53, 114, 198, 0.18)"]])
        expect(result[:datasets].map { |line| line.values_at(:name, :hollow) }).to eq([[stock.symbol, nil], ["MSFT", true]])
      end

      it "gives a fall that rounds to zero as a plain zero" do
        falls = [100_000.0, 99_996.0].map.with_index { |close, day| build(:stock_value, asset: stock, date: Date.new(2026, 1, 5) + day, close: close) }
        result = described_class.call(asset: stock, asset_values: falls, comparison_asset: comparison_stock, comparison_asset_values: falls)

        expect(result[:datasets].first[:data].map(&:to_s)).to eq(%w[0.0 0.0])
      end

      it "only includes dates where both stocks have values" do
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
        # Normalized: first common date = 0%, second = % change from first
        expect(result[:datasets].first[:data].first).to be_within(0.001).of(0.0)
        expect(result[:datasets].first[:data].second).to eq(0.66)
        expect(result[:datasets].second[:data].first).to be_within(0.001).of(0.0)
        expect(result[:datasets].second[:data].second).to eq(0.33)
      end

      it "normalizes both datasets to 0% on the first common date" do
        result = described_class.new(
          asset: stock,
          asset_values: asset_values,
          comparison_asset: comparison_stock,
          comparison_asset_values: comparison_stock_values
        ).call

        expect(result[:datasets].first[:data].first).to be_within(0.001).of(0.0)
        expect(result[:datasets].second[:data].first).to be_within(0.001).of(0.0)
      end

      it "computes correct % change values" do
        main_values = [
          create(:stock_value, asset: stock, date: 3.days.ago, close: 100.0),
          create(:stock_value, asset: stock, date: 2.days.ago, close: 110.0),
          create(:stock_value, asset: stock, date: 1.day.ago, close: 120.0)
        ]
        comparison_values = [
          create(:stock_value, asset: comparison_stock, date: 3.days.ago, close: 200.0),
          create(:stock_value, asset: comparison_stock, date: 2.days.ago, close: 200.0),
          create(:stock_value, asset: comparison_stock, date: 1.day.ago, close: 200.0)
        ]

        result = described_class.new(
          asset: stock,
          asset_values: main_values,
          comparison_asset: comparison_stock,
          comparison_asset_values: comparison_values
        ).call

        result[:datasets].first[:data].zip([0.0, 10.0, 20.0]).each do |actual, expected|
          expect(actual).to be_within(0.001).of(expected)
        end
        expect(result[:datasets].second[:data]).to all(be_within(0.001).of(0.0))
      end

      context "with a zero first price" do
        it "returns all nil values" do
          # Bypass DB to test normalize_to_percent with zero
          zero_value = Struct.new(:date, :close).new(3.days.ago.to_date, 0.0)
          nonzero_value = Struct.new(:date, :close).new(2.days.ago.to_date, 10.0)
          comparison_value1 = Struct.new(:date, :close).new(3.days.ago.to_date, 100.0)
          comparison_value2 = Struct.new(:date, :close).new(2.days.ago.to_date, 110.0)

          result = described_class.new(
            asset: stock,
            asset_values: [zero_value, nonzero_value],
            comparison_asset: comparison_stock,
            comparison_asset_values: [comparison_value1, comparison_value2]
          ).call

          expect(result[:datasets].first[:data]).to eq([nil, nil])
        end
      end

      context "with only one common date" do
        it "returns [0.0] for both datasets" do
          main_values = [
            create(:stock_value, asset: stock, date: 1.day.ago, close: 150.0)
          ]
          comparison_values = [
            create(:stock_value, asset: comparison_stock, date: 1.day.ago, close: 300.0)
          ]

          result = described_class.new(
            asset: stock,
            asset_values: main_values,
            comparison_asset: comparison_stock,
            comparison_asset_values: comparison_values
          ).call

          expect(result[:datasets].first[:data]).to eq([0.0])
          expect(result[:datasets].second[:data]).to eq([0.0])
        end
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
