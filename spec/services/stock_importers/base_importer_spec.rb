# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockImporters::BaseImporter do
  let(:importer) { described_class.new(symbol: "TEST", name: "Test Company") }

  describe "#initialize" do
    it "sets the basic attributes" do
      expect(importer.instance_variable_get(:@symbol)).to eq("TEST")
      expect(importer.instance_variable_get(:@name)).to eq("Test Company")
      expect(importer.instance_variable_get(:@index)).to eq("Unknown")
    end

    it "initializes import stats" do
      expect(importer.import_stats).to eq({ imported: 0, skipped: 0, errors: 0 })
    end
  end

  describe "#create_or_find_stock" do
    it "creates a new stock if it doesn't exist" do
      expect { importer.send(:create_or_find_stock) }.to change(Stock, :count).by(1)

      stock = Stock.last
      expect(stock.symbol).to eq("TEST")
      expect(stock.name).to eq("Test Company")
    end

    it "finds existing stock if it exists" do
      existing_stock = create(:stock, symbol: "TEST", name: "Test Company")

      expect { importer.send(:create_or_find_stock) }.not_to change(Stock, :count)
      expect(importer.stock).to eq(existing_stock)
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
