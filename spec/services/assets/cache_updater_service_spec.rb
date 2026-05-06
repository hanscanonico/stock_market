# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::CacheUpdaterService do
  let(:stock) { create(:stock) }

  describe ".call" do
    context "when asset has no values" do
      it "sets current_price to nil" do
        described_class.call(stock)
        expect(stock.reload.current_price).to be_nil
      end

      it "sets current_price_date to nil" do
        described_class.call(stock)
        expect(stock.reload.current_price_date).to be_nil
      end

      it "sets daily_change_percent to nil" do
        described_class.call(stock)
        expect(stock.reload.daily_change_percent).to be_nil
      end

      it "does not raise" do
        expect { described_class.call(stock) }.not_to raise_error
      end
    end

    context "when asset has values" do
      let!(:older_value) do
        create(:stock_value, asset: stock, date: 2.days.ago, open: 90.0, close: 95.0)
      end
      let!(:latest_value) do
        create(:stock_value, asset: stock, date: 1.day.ago, open: 100.0, close: 110.0)
      end

      before { described_class.call(stock) }

      it "sets current_price to the latest close" do
        expect(stock.reload.current_price).to eq(latest_value.close)
      end

      it "sets current_price_date to the latest date" do
        expect(stock.reload.current_price_date).to eq(latest_value.date)
      end

      it "sets daily_change_percent to the latest daily_return" do
        expect(stock.reload.daily_change_percent).to eq(latest_value.daily_return)
      end
    end

    context "when asset has a single value" do
      let!(:only_value) do
        create(:stock_value, asset: stock, date: 1.day.ago, open: 50.0, close: 55.0)
      end

      it "does not raise" do
        expect { described_class.call(stock) }.not_to raise_error
      end

      it "sets current_price from the single value" do
        described_class.call(stock)
        expect(stock.reload.current_price).to eq(only_value.close)
      end
    end
  end
end
