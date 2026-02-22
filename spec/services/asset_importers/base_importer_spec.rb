# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetImporters::BaseImporter do
  let(:importer) { described_class.new(symbol: "TEST", name: "Test Company") }

  describe "#initialize" do
    it "sets the basic attributes" do
      expect(importer.instance_variable_get(:@symbol)).to eq("TEST")
      expect(importer.instance_variable_get(:@name)).to eq("Test Company")
    end

    it "initializes import stats" do
      expect(importer.import_stats).to eq({ imported: 0, skipped: 0, errors: 0 })
    end
  end

  describe "#create_or_find_asset" do
    it "creates a new asset if it doesn't exist" do
      expect { importer.send(:create_or_find_asset) }.to change(Stock, :count).by(1)

      asset = Stock.last
      expect(asset.symbol).to eq("TEST")
      expect(asset.name).to eq("Test Company")
    end

    it "finds existing asset if it exists" do
      existing_asset = create(:stock, symbol: "TEST", name: "Test Company")

      expect { importer.send(:create_or_find_asset) }.not_to change(Stock, :count)
      expect(importer.asset).to eq(existing_asset)
    end

    it "sets currency from NAMES constants on new assets" do
      aapl_importer = described_class.new(symbol: "AAPL", name: "Apple Inc.")
      aapl_importer.send(:create_or_find_asset)

      expect(aapl_importer.asset.currency).to eq("USD")
    end

    it "sets EUR currency for Paris-listed stocks" do
      aca_importer = described_class.new(symbol: "ACA.PA", name: "Crédit Agricole")
      aca_importer.send(:create_or_find_asset)

      expect(aca_importer.asset.currency).to eq("EUR")
    end

    it "sets base_currency and quote_currency for forex pairs" do
      fx_importer = described_class.new(symbol: "EURUSD=X", name: "EUR/USD")
      fx_importer.send(:create_or_find_asset)

      expect(fx_importer.asset.base_currency).to eq("EUR")
      expect(fx_importer.asset.quote_currency).to eq("USD")
    end

    it "does not change currency on existing assets" do
      existing_asset = create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "EUR")

      aapl_importer = described_class.new(symbol: "AAPL", name: "Apple Inc.")
      aapl_importer.send(:create_or_find_asset)

      expect(existing_asset.reload.currency).to eq("EUR")
    end
  end

  describe "#parse_date" do
    it "parses standard date format" do
      date = importer.send(:parse_date, "2025-01-15")
      expect(date).to eq(Date.new(2025, 1, 15))
    end

    it "parses datetime format" do
      date = importer.send(:parse_date, "2025-01-15 10:30:00")
      expect(date).to eq(Date.new(2025, 1, 15))
    end

    it "parses timezone-aware datetime format" do
      date = importer.send(:parse_date, "2025-01-15 10:30:00-04:00")
      expect(date).to eq(Date.new(2025, 1, 15))
    end

    it "returns nil for invalid date" do
      date = importer.send(:parse_date, "invalid-date")
      expect(date).to be_nil
    end

    it "returns nil for nil input" do
      date = importer.send(:parse_date, nil)
      expect(date).to be_nil
    end
  end
end
