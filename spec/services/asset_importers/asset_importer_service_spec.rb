# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetImporters::AssetImporterService do
  let(:file_path) { Rails.root.join("spec/fixtures/sample_stock_data.csv") }
  let(:importer) do
    described_class.new(
      file_path: file_path,
      symbol: "TEST",
      name: "Test Company"
    )
  end

  before do
    # Create a sample CSV file for testing
    CSV.open(file_path, "w", headers: true) do |csv|
      csv << ["Date", "Open", "High", "Low", "Close", "Volume", "Dividends", "Stock Splits"]
      csv << ["2025-01-15", "100.0", "105.0", "95.0", "102.0", "1000000", "0.0", "0.0"]
      csv << ["2025-01-16", "102.0", "108.0", "98.0", "106.0", "1100000", "0.0", "0.0"]
    end
  end

  after do
    FileUtils.rm_f(file_path)
  end

  describe ".call" do
    it "creates an asset with the correct symbol and name" do
      result = importer.call

      expect(result[:asset].symbol).to eq("TEST")
      expect(result[:asset].name).to eq("Test Company")
    end

    it "auto-generates description if not provided" do
      result = importer.call

      expect(result[:asset].description).to eq("Test Company (TEST)")
    end
  end

  describe "#import" do
    it "creates a stock and imports stock values" do
      expect { importer.import }.to change(Assets::Stock, :count).by(1)
                                                                 .and change(Assets::Value, :count).by(2)

      stock = Assets::Stock.last
      expect(stock.symbol).to eq("TEST")
      expect(stock.name).to eq("Test Company")
      # expect(stock.category).to eq("stock") # auto-detected

      stock_values = stock.asset_values.order(:date)
      expect(stock_values.count).to eq(2)
      expect(stock_values.first.date).to eq(Date.new(2025, 1, 15))
      expect(stock_values.first.close).to eq(102.0)
    end

    it "sets the correct category for index symbols" do
      index_importer = described_class.new(
        file_path: file_path,
        symbol: "^GSPC",
        name: "S&P 500"
      )

      expect { index_importer.import }.to change(Assets::Index, :count).by(1)

      index = Assets::Index.find_by(symbol: "^GSPC")
      expect(index).to be_present
    end

    it "allows explicit category override" do
      custom_importer = described_class.new(
        file_path: file_path,
        symbol: "TEST",
        name: "Test Company",
        category: "crypto"
      )

      expect { custom_importer.import }.to change(Assets::Crypto, :count).by(1)

      crypto = Assets::Crypto.find_by(symbol: "TEST")
      expect(crypto).to be_present
    end

    it "skips duplicate stock values" do
      # Import once
      importer.import

      # Import again - should skip duplicates
      result = nil
      expect { result = importer.import }.not_to change(Assets::Value, :count)

      # Check that skipped count increased
      expect(result[:import_stats][:skipped]).to eq(2)
    end

    it "handles invalid CSV data gracefully" do
      # Create CSV with invalid data
      CSV.open(file_path, "w", headers: true) do |csv|
        csv << ["Date", "Open", "High", "Low", "Close", "Volume", "Dividends", "Stock Splits"]
        csv << ["invalid-date", "100.0", "105.0", "95.0", "102.0", "1000000", "0.0", "0.0"]
      end

      expect { importer.import }.to change(Assets::Stock, :count).by(1)
                                                                 .and change(Assets::Value, :count).by(0)
    end
  end

  describe "#build_attributes_from_row" do
    let(:row) { CSV::Row.new(headers, values) }
    let(:headers) { ["Date", "Open", "High", "Low", "Close", "Volume", "Dividends", "Stock Splits"] }
    let(:values) { ["2025-01-15", "100.0", "105.0", "95.0", "102.0", "1000000", "0.0", "0.0"] }

    before do
      # Set the headers instance variable directly
      importer.instance_variable_set(:@headers, headers)
    end

    it "builds correct attributes from CSV row" do
      attributes = importer.send(:build_attributes_from_row, row)

      expect(attributes[:date]).to eq(Date.new(2025, 1, 15))
      expect(attributes[:open]).to eq(100.0)
      expect(attributes[:high]).to eq(105.0)
      expect(attributes[:low]).to eq(95.0)
      expect(attributes[:close]).to eq(102.0)
      expect(attributes[:volume]).to eq(1_000_000)
      expect(attributes[:dividends]).to eq(0.0)
      expect(attributes[:stock_splits]).to eq(0.0)
    end
  end
end
