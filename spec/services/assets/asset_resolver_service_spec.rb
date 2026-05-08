# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::AssetResolverService, type: :service do
  describe ".call" do
    context "when asset does not exist" do
      it "creates a new asset" do
        expect do
          described_class.call(symbol: "AAPL", name: "Apple Inc.", category: "stock")
        end.to change(Assets::Stock, :count).by(1)
      end

      it "returns newly_created: true" do
        result = described_class.call(symbol: "AAPL", name: "Apple Inc.", category: "stock")
        expect(result[:newly_created]).to be true
      end

      it "returns a persisted asset with the given symbol and name" do
        result = described_class.call(symbol: "AAPL", name: "Apple Inc.", category: "stock")
        expect(result[:asset]).to be_a(Assets::Stock)
        expect(result[:asset]).to be_persisted
        expect(result[:asset].symbol).to eq("AAPL")
        expect(result[:asset].name).to eq("Apple Inc.")
      end

      it "assigns currency for standard assets" do
        result = described_class.call(symbol: "AAPL", name: "Apple Inc.", category: "stock")
        expect(result[:asset].currency).to eq("USD")
      end

      it "assigns base_currency and quote_currency for forex pairs" do
        result = described_class.call(symbol: "EURUSD=X", name: "EUR/USD", category: "foreign_exchange")
        expect(result[:asset].base_currency).to eq("EUR")
        expect(result[:asset].quote_currency).to eq("USD")
      end
    end

    context "when asset already exists" do
      let!(:stock) { create(:stock, symbol: "AAPL", name: "Old Name", currency: "EUR") }

      it "does not create a new asset" do
        expect do
          described_class.call(symbol: "AAPL", name: "New Name", category: "stock")
        end.not_to change(Assets::Stock, :count)
      end

      it "returns newly_created: false" do
        result = described_class.call(symbol: "AAPL", name: "New Name", category: "stock")
        expect(result[:newly_created]).to be false
      end

      it "returns the existing asset" do
        result = described_class.call(symbol: "AAPL", name: "New Name", category: "stock")
        expect(result[:asset]).to eq(stock)
      end

      it "updates the name" do
        result = described_class.call(symbol: "AAPL", name: "New Name", category: "stock")
        expect(result[:asset].name).to eq("New Name")
      end

      it "does not reassign currency" do
        result = described_class.call(symbol: "AAPL", name: "New Name", category: "stock")
        expect(result[:asset].currency).to eq("EUR")
      end
    end
  end
end
