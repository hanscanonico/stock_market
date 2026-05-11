# frozen_string_literal: true

require "rails_helper"

RSpec.describe Asset, type: :model do
  describe ".model_class_for_category" do
    it "maps known categories to the correct class" do
      expect(Asset.model_class_for_category("stock")).to eq(Assets::Stock)
      expect(Asset.model_class_for_category("crypto")).to eq(Assets::Crypto)
      expect(Asset.model_class_for_category("index")).to eq(Assets::Index)
      expect(Asset.model_class_for_category("foreign_exchange")).to eq(Assets::ForeignExchange)
      expect(Asset.model_class_for_category("commodity")).to eq(Assets::Commodity)
      expect(Asset.model_class_for_category("interest_rate")).to eq(Assets::InterestRate)
      expect(Asset.model_class_for_category("bond")).to eq(Assets::Bond)
      expect(Asset.model_class_for_category("etf")).to eq(Assets::Etf)
    end

    it "returns nil for unknown category" do
      expect(Asset.model_class_for_category("unknown")).to be_nil
    end
  end

  describe ".categories" do
    it "returns all 8 category names" do
      expect(Asset.categories).to match_array(Asset::CATEGORIES)
    end
  end

  describe ".asset_classes" do
    it "returns all 8 asset classes" do
      expect(Asset.asset_classes).to match_array(
        [Assets::Stock, Assets::Crypto, Assets::Index, Assets::ForeignExchange,
         Assets::Commodity, Assets::InterestRate, Assets::Bond, Assets::Etf]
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

  describe "#category" do
    it "returns the category derived from assetable_type" do
      {
        "Assets::Stock" => "stock", "Assets::Crypto" => "crypto",
        "Assets::Index" => "index", "Assets::ForeignExchange" => "foreign_exchange",
        "Assets::Commodity" => "commodity", "Assets::InterestRate" => "interest_rate",
        "Assets::Bond" => "bond", "Assets::Etf" => "etf"
      }.each do |type, expected|
        asset = build(:asset, assetable_type: type)
        expect(asset.category).to eq(expected)
      end
    end
  end
end
