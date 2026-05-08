# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Base, type: :model do
  describe ".model_class_for_category" do
    it "maps known categories to the correct class" do
      expect(Assets::Base.model_class_for_category("stock")).to eq(Assets::Stock)
      expect(Assets::Base.model_class_for_category("crypto")).to eq(Assets::Crypto)
      expect(Assets::Base.model_class_for_category("index")).to eq(Assets::Index)
      expect(Assets::Base.model_class_for_category("foreign_exchange")).to eq(Assets::ForeignExchange)
      expect(Assets::Base.model_class_for_category("commodity")).to eq(Assets::Commodity)
      expect(Assets::Base.model_class_for_category("interest_rate")).to eq(Assets::InterestRate)
      expect(Assets::Base.model_class_for_category("bond")).to eq(Assets::Bond)
      expect(Assets::Base.model_class_for_category("etf")).to eq(Assets::Etf)
    end

    it "returns nil for unknown category" do
      expect(Assets::Base.model_class_for_category("unknown")).to be_nil
    end
  end

  describe ".categories" do
    it "returns all category names matching Assets::Base::Category::ALL" do
      expect(Assets::Base.categories).to match_array(Assets::Base::Category::ALL)
    end
  end

  describe ".category_name" do
    {
      Assets::Stock => Assets::Base::Category::STOCK,
      Assets::Crypto => Assets::Base::Category::CRYPTO,
      Assets::Index => Assets::Base::Category::INDEX,
      Assets::ForeignExchange => Assets::Base::Category::FOREIGN_EXCHANGE,
      Assets::Commodity => Assets::Base::Category::COMMODITY,
      Assets::InterestRate => Assets::Base::Category::INTEREST_RATE,
      Assets::Bond => Assets::Base::Category::BOND,
      Assets::Etf => Assets::Base::Category::ETF
    }.each do |klass, expected|
      it "returns #{expected} for #{klass}" do
        expect(klass.category_name).to eq(expected)
      end
    end
  end

  describe ".asset_classes" do
    it "returns all 8 asset classes" do
      expect(Assets::Base.asset_classes).to match_array(
        [Assets::Stock, Assets::Crypto, Assets::Index, Assets::ForeignExchange, Assets::Commodity, Assets::InterestRate, Assets::Bond, Assets::Etf]
      )
    end
  end

  describe ".find_by_symbol" do
    let!(:stock) { create(:stock, symbol: "AAPL") }
    let!(:crypto) { create(:crypto, symbol: "BTC") }

    it "finds a stock by symbol" do
      expect(Assets::Base.find_by_symbol("AAPL")).to eq(stock)
    end

    it "finds a crypto by symbol" do
      expect(Assets::Base.find_by_symbol("BTC")).to eq(crypto)
    end

    context "when symbol does not exist" do
      it "returns nil" do
        expect(Assets::Base.find_by_symbol("NOTEXIST")).to be_nil
      end
    end
  end

  describe ".find_by_symbol!" do
    let!(:stock) { create(:stock, symbol: "TSLA") }

    context "when found" do
      it "returns the asset" do
        expect(Assets::Base.find_by_symbol!("TSLA")).to eq(stock)
      end
    end

    context "when not found" do
      it "raises ActiveRecord::RecordNotFound" do
        expect { Assets::Base.find_by_symbol!("NOTEXIST") }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end
end
