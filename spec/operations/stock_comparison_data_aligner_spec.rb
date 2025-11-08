# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockComparisonDataAligner do
  let(:main_stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let(:comparison_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }

  describe ".call" do
    let(:main_stock_values) do
      [
        create(:stock_value, stock: main_stock, date: Date.parse("2024-01-01"), close: 100.0),
        create(:stock_value, stock: main_stock, date: Date.parse("2024-01-02"), close: 110.0),
        create(:stock_value, stock: main_stock, date: Date.parse("2024-01-03"), close: 120.0)
      ]
    end

    let(:comparison_stock_values) do
      [
        create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-01"), close: 200.0),
        create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-03"), close: 220.0)
      ]
    end

    it "aligns comparison data with main stock dates" do
      result = described_class.call(main_stock_values, comparison_stock_values)

      expect(result).to eq([200.0, nil, 220.0])
    end

    context "when comparison stock has matching dates" do
      let(:comparison_stock_values) do
        [
          create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-01"), close: 200.0),
          create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-02"), close: 210.0),
          create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-03"), close: 220.0)
        ]
      end

      it "returns all matching values" do
        result = described_class.call(main_stock_values, comparison_stock_values)

        expect(result).to eq([200.0, 210.0, 220.0])
      end
    end

    context "when comparison stock has no matching dates" do
      let(:comparison_stock_values) do
        [
          create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-10"), close: 200.0),
          create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-11"), close: 210.0)
        ]
      end

      it "returns array of nil values" do
        result = described_class.call(main_stock_values, comparison_stock_values)

        expect(result).to eq([nil, nil, nil])
      end
    end
  end
end
