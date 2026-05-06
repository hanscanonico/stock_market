# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceStatsCalculatorService do
  describe ".call" do
    let(:stock) { create(:stock) }

    context "with sufficient stock values" do
      let!(:first_value) { create(:stock_value, asset: stock, date: 2.days.ago, close: 100.0) }
      let!(:last_value) { create(:stock_value, asset: stock, date: 1.day.ago, close: 110.0) }

      it "returns price statistics" do
        stock_values = stock.asset_values.order(:date)
        result = described_class.call(stock_values)

        expect(result).to eq({
          first_price: 100.0,
          last_price: 110.0,
          price_change: 10.0,
          percent_change: 10.0
        })
      end
    end

    context "with negative price change" do
      let!(:first_value) { create(:stock_value, asset: stock, date: 2.days.ago, close: 100.0) }
      let!(:last_value) { create(:stock_value, asset: stock, date: 1.day.ago, close: 90.0) }

      it "returns negative statistics" do
        stock_values = stock.asset_values.order(:date)
        result = described_class.call(stock_values)

        expect(result[:price_change]).to eq(-10.0)
        expect(result[:percent_change]).to eq(-10.0)
      end
    end

    context "with zero first price" do
      let!(:first_value) { create(:stock_value, asset: stock, date: 2.days.ago, open: 0.0, high: 5.0, low: 0.0, close: 0.0) }
      let!(:last_value) { create(:stock_value, asset: stock, date: 1.day.ago, close: 100.0) }

      it "returns zero percent change to avoid division by zero" do
        stock_values = stock.asset_values.order(:date)
        result = described_class.call(stock_values)

        expect(result[:percent_change]).to eq(0)
      end
    end

    context "with only one stock value" do
      let!(:single_value) { create(:stock_value, asset: stock, date: 1.day.ago, close: 100.0) }

      it "returns nil" do
        stock_values = stock.asset_values.order(:date)
        result = described_class.call(stock_values)

        expect(result).to be_nil
      end
    end

    context "with empty stock values" do
      it "returns nil" do
        result = described_class.call([])

        expect(result).to be_nil
      end
    end
  end
end
