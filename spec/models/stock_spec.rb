# frozen_string_literal: true

require "rails_helper"

RSpec.describe Stock, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:stock_values).dependent(:destroy) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:symbol) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:symbol) }
  end

  describe "enums" do
    it "defines category enum with correct values" do
      expect(Stock.categories).to eq(
        "stock" => "stock",
        "index" => "index",
        "foreign_exchange" => "foreign_exchange",
        "crypto" => "crypto",
        "commodity" => "commodity",
        "interest_rate" => "interest_rate",
        "bond" => "bond"
      )
    end

    it "generates prefixed methods" do
      stock = create(:stock, category: "index")
      expect(stock).to respond_to(:category_index?)
      expect(stock.category_index?).to be true
    end
  end

  describe "scopes" do
    describe ".recently_synced" do
      let!(:old_stock) { create(:stock, last_synced_at: 2.days.ago) }
      let!(:recent_stock) { create(:stock, last_synced_at: 1.hour.ago) }
      let!(:never_synced_stock) { create(:stock, last_synced_at: nil) }

      it "orders stocks by last_synced_at descending (most recent first)" do
        synced_stocks = Stock.recently_synced.where.not(last_synced_at: nil)
        expect(synced_stocks.first).to eq(recent_stock)
        expect(synced_stocks.second).to eq(old_stock)
      end

      it "includes stocks that have been synced" do
        expect(Stock.recently_synced).to include(recent_stock, old_stock)
      end
    end

    describe ".search" do
      let!(:apple_stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
      let!(:microsoft_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }

      it "searches by symbol (case insensitive)" do
        expect(Stock.search("aapl")).to include(apple_stock)
        expect(Stock.search("AAPL")).to include(apple_stock)
        expect(Stock.search("aapl")).not_to include(microsoft_stock)
      end

      it "searches by name (case insensitive)" do
        expect(Stock.search("apple")).to include(apple_stock)
        expect(Stock.search("APPLE")).to include(apple_stock)
        expect(Stock.search("microsoft")).to include(microsoft_stock)
      end

      it "returns partial matches" do
        expect(Stock.search("app")).to include(apple_stock)
        expect(Stock.search("micro")).to include(microsoft_stock)
      end

      it "returns empty when no match" do
        expect(Stock.search("xyz123")).to be_empty
      end
    end
  end

  describe "#latest_stock_value" do
    let(:stock) { create(:stock) }

    context "when stock has no values" do
      it "returns nil" do
        expect(stock.latest_stock_value).to be_nil
      end
    end

    context "when stock has values" do
      let!(:old_value) { create(:stock_value, stock: stock, date: 1.week.ago) }
      let!(:new_value) { create(:stock_value, stock: stock, date: 1.day.ago) }

      it "returns the most recent stock value" do
        expect(stock.latest_stock_value).to eq(new_value)
      end
    end
  end

  describe "#processed_name" do
    context "when custom_name is set" do
      let(:stock) { create(:stock, name: "Apple Inc.", custom_name: "Apple") }

      it "returns custom_name" do
        expect(stock.processed_name).to eq("Apple")
      end
    end

    context "when custom_name is nil" do
      let(:stock) { create(:stock, name: "Apple Inc.", custom_name: nil) }

      it "returns name" do
        expect(stock.processed_name).to eq("Apple Inc.")
      end
    end

    context "when custom_name is blank" do
      let(:stock) { create(:stock, name: "Apple Inc.", custom_name: "") }

      it "returns name" do
        expect(stock.processed_name).to eq("Apple Inc.")
      end
    end
  end

  describe ".determine_category" do
    it "returns 'stock' for known stock symbols" do
      expect(Stock.determine_category("AAPL")).to eq("stock")
      expect(Stock.determine_category("MSFT")).to eq("stock")
    end

    it "returns 'index' for known index symbols" do
      expect(Stock.determine_category("^GSPC")).to eq("index")
      expect(Stock.determine_category("^DJI")).to eq("index")
    end

    it "returns 'crypto' for known crypto symbols" do
      expect(Stock.determine_category("BTC/USD")).to eq("crypto")
      expect(Stock.determine_category("ETH/USD")).to eq("crypto")
    end

    it "returns 'foreign_exchange' for known forex symbols" do
      expect(Stock.determine_category("EUR/USD")).to eq("foreign_exchange")
      expect(Stock.determine_category("GBP/USD")).to eq("foreign_exchange")
    end

    it "returns 'commodity' for known commodity symbols" do
      expect(Stock.determine_category("XAU/USD")).to eq("commodity")
      expect(Stock.determine_category("WTI")).to eq("commodity")
    end

    it "returns 'interest_rate' for known interest rate symbols" do
      expect(Stock.determine_category("US10Y")).to eq("interest_rate")
      expect(Stock.determine_category("US2Y")).to eq("interest_rate")
    end

    it "returns 'index' for symbols starting with ^" do
      expect(Stock.determine_category("^UNKNOWN")).to eq("index")
    end

    it "returns 'stock' as default for unknown symbols" do
      expect(Stock.determine_category("UNKNOWN")).to eq("stock")
    end
  end

  describe "category auto-detection on create" do
    it "auto-detects category for known index symbols" do
      stock = Stock.create!(symbol: "^GSPC", name: "S&P 500")
      expect(stock.category).to eq("index")
    end

    it "auto-detects category for known stock symbols" do
      stock = Stock.create!(symbol: "AAPL", name: "Apple Inc.")
      expect(stock.category).to eq("stock")
    end

    it "uses explicitly provided category over auto-detection" do
      stock = Stock.create!(symbol: "AAPL", name: "Apple Inc.", category: "crypto")
      expect(stock.category).to eq("crypto")
    end

    it "defaults to stock for unknown symbols" do
      stock = Stock.create!(symbol: "UNKNOWN123", name: "Unknown Company")
      expect(stock.category).to eq("stock")
    end
  end

  describe ".all_defined_symbols" do
    it "returns an array of symbol hashes" do
      result = Stock.all_defined_symbols
      expect(result).to be_an(Array)
      expect(result).not_to be_empty
    end

    it "includes required keys for each symbol" do
      result = Stock.all_defined_symbols
      first_symbol = result.first

      expect(first_symbol).to have_key(:symbol)
      expect(first_symbol).to have_key(:name)
      expect(first_symbol).to have_key(:category)
    end

    it "includes known stock symbols" do
      result = Stock.all_defined_symbols
      aapl = result.find { |s| s[:symbol] == "AAPL" }

      expect(aapl).to be_present
      expect(aapl[:name]).to eq("Apple Inc.")
      expect(aapl[:category]).to eq("stock")
    end

    it "includes known index symbols" do
      result = Stock.all_defined_symbols
      sp500 = result.find { |s| s[:symbol] == "^GSPC" }

      expect(sp500).to be_present
      expect(sp500[:name]).to eq("S&P 500")
      expect(sp500[:category]).to eq("index")
    end

    it "returns symbols sorted alphabetically" do
      result = Stock.all_defined_symbols
      symbols = result.pluck(:symbol)

      expect(symbols).to eq(symbols.sort)
    end

    it "includes all categories" do
      result = Stock.all_defined_symbols
      categories = result.pluck(:category).uniq.sort

      expect(categories).to include("stock", "index", "crypto", "foreign_exchange", "commodity", "interest_rate", "bond")
    end
  end
end
