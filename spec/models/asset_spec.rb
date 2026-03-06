# frozen_string_literal: true

require "rails_helper"

RSpec.describe Asset, type: :model do
  describe ".model_class_for_category" do
    it "maps known categories to the correct class" do
      expect(Asset.model_class_for_category("stock")).to eq(Stock)
      expect(Asset.model_class_for_category("crypto")).to eq(Crypto)
      expect(Asset.model_class_for_category("index")).to eq(Index)
      expect(Asset.model_class_for_category("foreign_exchange")).to eq(ForeignExchange)
      expect(Asset.model_class_for_category("commodity")).to eq(Commodity)
      expect(Asset.model_class_for_category("interest_rate")).to eq(InterestRate)
      expect(Asset.model_class_for_category("bond")).to eq(Bond)
      expect(Asset.model_class_for_category("etf")).to eq(Etf)
    end

    it "returns nil for unknown category" do
      expect(Asset.model_class_for_category("unknown")).to be_nil
    end
  end

  describe ".asset_classes" do
    it "returns all 8 asset classes" do
      expect(Asset.asset_classes).to match_array(
        [Stock, Crypto, Index, ForeignExchange, Commodity, InterestRate, Bond, Etf]
      )
    end
  end

  describe ".find_by_symbol" do
    let!(:stock) { create(:stock, symbol: "AAPL") }
    let!(:crypto) { create(:crypto, symbol: "BTC") }

    it "finds a stock by symbol" do
      expect(Asset.find_by_symbol("AAPL")).to eq(stock)
    end

    it "finds a crypto by symbol" do
      expect(Asset.find_by_symbol("BTC")).to eq(crypto)
    end

    context "when symbol does not exist" do
      it "returns nil" do
        expect(Asset.find_by_symbol("NOTEXIST")).to be_nil
      end
    end
  end

  describe ".find_by_symbol!" do
    let!(:stock) { create(:stock, symbol: "TSLA") }

    context "when found" do
      it "returns the asset" do
        expect(Asset.find_by_symbol!("TSLA")).to eq(stock)
      end
    end

    context "when not found" do
      it "raises ActiveRecord::RecordNotFound" do
        expect { Asset.find_by_symbol!("NOTEXIST") }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end
end
