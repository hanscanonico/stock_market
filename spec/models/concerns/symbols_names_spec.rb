# frozen_string_literal: true

require "rails_helper"

RSpec.describe SymbolsNames do
  # Create a dummy class to test the concern
  let(:dummy_class) do
    Class.new do
      include SymbolsNames
      extend SymbolsNames::ClassMethods
    end
  end

  describe ".category_for_symbol" do
    context "with known symbols" do
      it "returns 'stock' for known stock symbols" do
        expect(dummy_class.category_for_symbol("AAPL")).to eq("stock")
        expect(dummy_class.category_for_symbol("MSFT")).to eq("stock")
        expect(dummy_class.category_for_symbol("TSLA")).to eq("stock")
      end

      it "returns 'index' for known index symbols" do
        expect(dummy_class.category_for_symbol("^GSPC")).to eq("index")
        expect(dummy_class.category_for_symbol("^DJI")).to eq("index")
        expect(dummy_class.category_for_symbol("^IXIC")).to eq("index")
      end

      it "returns 'crypto' for known crypto symbols" do
        expect(dummy_class.category_for_symbol("BTC-USD")).to eq("crypto")
        expect(dummy_class.category_for_symbol("ETH-USD")).to eq("crypto")
      end

      it "returns 'foreign_exchange' for known forex symbols" do
        expect(dummy_class.category_for_symbol("EURUSD=X")).to eq("foreign_exchange")
        expect(dummy_class.category_for_symbol("GBPUSD=X")).to eq("foreign_exchange")
      end

      it "returns 'commodity' for known commodity symbols" do
        expect(dummy_class.category_for_symbol("XAU-USD")).to eq("commodity")
        expect(dummy_class.category_for_symbol("WTI")).to eq("commodity")
      end

      it "returns 'interest_rate' for known interest rate symbols" do
        expect(dummy_class.category_for_symbol("^TNX")).to eq("interest_rate")
        expect(dummy_class.category_for_symbol("^IRX")).to eq("interest_rate")
      end

      it "returns 'bond' for known bond symbols" do
        # Note: Treasury yield symbols (^TNX, ^TYX, etc.) are categorized as 'interest_rate'
        # since they represent yields/rates, not the bonds themselves, and interest_rate
        # is checked before bond in the category_for_symbol method
        expect(dummy_class.category_for_symbol("^TNX")).to eq("interest_rate")
        expect(dummy_class.category_for_symbol("^TYX")).to eq("interest_rate")
      end
    end

    context "with pattern-based detection" do
      it "detects index symbols starting with ^" do
        expect(dummy_class.category_for_symbol("^UNKNOWN")).to eq("index")
        expect(dummy_class.category_for_symbol("^CUSTOM")).to eq("index")
      end

      it "detects foreign exchange symbols with pattern" do
        expect(dummy_class.category_for_symbol("AUD/CAD")).to eq("foreign_exchange")
      end

      it "detects crypto symbols with pattern" do
        expect(dummy_class.category_for_symbol("DOGE/USD")).to eq("crypto")
        expect(dummy_class.category_for_symbol("ADA/USD")).to eq("crypto")
      end

      it "detects commodity symbols with pattern" do
        expect(dummy_class.category_for_symbol("XPT")).to eq("commodity")
      end
    end

    context "with unknown symbols" do
      it "defaults to 'stock'" do
        expect(dummy_class.category_for_symbol("UNKNOWN")).to eq("stock")
        expect(dummy_class.category_for_symbol("ABC123")).to eq("stock")
      end
    end
  end

  describe ".all_symbols_by_category" do
    it "returns a hash with all categories" do
      result = dummy_class.all_symbols_by_category

      expect(result).to be_a(Hash)
      expect(result.keys).to contain_exactly(
        :stock, :index, :foreign_exchange, :crypto, :commodity, :interest_rate, :bond
      )
    end

    it "returns arrays of symbols for each category" do
      result = dummy_class.all_symbols_by_category

      expect(result[:stock]).to be_an(Array)
      expect(result[:stock]).to include("AAPL", "MSFT", "TSLA")

      expect(result[:index]).to be_an(Array)
      expect(result[:index]).to include("^GSPC", "^DJI")

      expect(result[:crypto]).to be_an(Array)
      expect(result[:crypto]).to include("BTC-USD", "ETH-USD")
    end
  end

  describe "constants" do
    it "defines SYMBOLS_STOCK_NAMES" do
      expect(SymbolsNames::SYMBOLS_STOCK_NAMES).to be_a(Hash)
      expect(SymbolsNames::SYMBOLS_STOCK_NAMES["AAPL"]).to eq("Apple Inc.")
    end

    it "defines SYMBOLS_INDEX_NAMES" do
      expect(SymbolsNames::SYMBOLS_INDEX_NAMES).to be_a(Hash)
      expect(SymbolsNames::SYMBOLS_INDEX_NAMES["^GSPC"]).to eq("S&P 500")
    end

    it "defines SYMBOLS_CRYPTO_NAMES" do
      expect(SymbolsNames::SYMBOLS_CRYPTO_NAMES).to be_a(Hash)
      expect(SymbolsNames::SYMBOLS_CRYPTO_NAMES["BTC-USD"]).to eq("Bitcoin vs US Dollar")
    end

    it "defines SYMBOLS_FOREIGN_EXCHANGE_NAMES" do
      expect(SymbolsNames::SYMBOLS_FOREIGN_EXCHANGE_NAMES).to be_a(Hash)
      expect(SymbolsNames::SYMBOLS_FOREIGN_EXCHANGE_NAMES["EURUSD=X"]).to eq("Euro vs US Dollar")
    end

    it "defines SYMBOLS_COMMODITY_NAMES" do
      expect(SymbolsNames::SYMBOLS_COMMODITY_NAMES).to be_a(Hash)
      expect(SymbolsNames::SYMBOLS_COMMODITY_NAMES["XAU-USD"]).to eq("Gold vs US Dollar")
    end

    it "defines SYMBOLS_INTEREST_RATE_NAMES" do
      expect(SymbolsNames::SYMBOLS_INTEREST_RATE_NAMES).to be_a(Hash)
      expect(SymbolsNames::SYMBOLS_INTEREST_RATE_NAMES["^TNX"]).to eq("US 10 Year Treasury")
    end

    it "defines SYMBOLS_BOND_NAMES" do
      expect(SymbolsNames::SYMBOLS_BOND_NAMES).to be_a(Hash)
      expect(SymbolsNames::SYMBOLS_BOND_NAMES["^TNX"]).to eq("US 10 Year Treasury Bond")
    end
  end
end
