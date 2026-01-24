# frozen_string_literal: true

require "rails_helper"
require "tempfile"

RSpec.describe StockImporters::CsvImporter do
  let(:symbol) { "TEST" }
  let(:name) { "Test Company" }
  let(:category) { "stock" }

  describe "#call" do
    context "with valid CSV file" do
      let(:csv_content) do
        <<~CSV
          Date,Open,High,Low,Close,Volume,Dividends,Stock Splits
          2024-01-01,100.0,105.0,95.0,102.0,1000000,0.0,0.0
          2024-01-02,102.0,108.0,100.0,107.0,1200000,0.0,0.0
        CSV
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { File.delete(file_path) if File.exist?(file_path) }

      it "creates stock record" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Stock.find_by(symbol: symbol)
        expect(stock).to be_present
        expect(stock.name).to eq(name)
      end

      it "imports stock values" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Stock.find_by(symbol: symbol)
        expect(stock.stock_values.count).to eq(2)
      end

      it "imports correct OHLCV values" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Stock.find_by(symbol: symbol)
        first_value = stock.stock_values.order(:date).first

        expect(first_value.date).to eq(Date.new(2024, 1, 1))
        expect(first_value.open).to eq(100.0)
        expect(first_value.high).to eq(105.0)
        expect(first_value.low).to eq(95.0)
        expect(first_value.close).to eq(102.0)
        expect(first_value.volume).to eq(1_000_000)
      end

      it "returns import stats" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        expect(importer.import_stats[:imported]).to eq(2)
        expect(importer.import_stats[:skipped]).to eq(0)
        expect(importer.import_stats[:errors]).to eq(0)
      end
    end

    context "with different header casing" do
      # Use valid OHLC values: low <= open/close <= high
      let(:csv_content) do
        <<~CSV
          DATE,OPEN,HIGH,LOW,CLOSE,VOLUME
          2024-01-01,100.0,110.0,90.0,105.0,1000000
        CSV
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { File.delete(file_path) if File.exist?(file_path) }

      it "handles uppercase headers" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Stock.find_by(symbol: symbol)
        expect(stock.stock_values.count).to eq(1)
      end
    end

    context "with custom column mapping" do
      # Use valid OHLC values: low <= open/close <= high
      let(:csv_content) do
        <<~CSV
          trading_date,opening_price,max_price,min_price,final_price,vol
          2024-01-01,100.0,110.0,90.0,105.0,1000000
        CSV
      end

      let(:custom_mapping) do
        {
          "trading_date" => "date",
          "opening_price" => "open",
          "max_price" => "high",
          "min_price" => "low",
          "final_price" => "close",
          "vol" => "volume"
        }
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { File.delete(file_path) if File.exist?(file_path) }

      it "uses custom column mapping" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category,
          column_mapping: custom_mapping
        )
        importer.call

        stock = Stock.find_by(symbol: symbol)
        expect(stock.stock_values.count).to eq(1)
      end
    end

    context "with duplicate records" do
      # Use valid OHLC values: low <= open/close <= high
      let(:csv_content) do
        <<~CSV
          Date,Open,High,Low,Close,Volume
          2024-01-01,100.0,110.0,90.0,105.0,1000000
        CSV
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { File.delete(file_path) if File.exist?(file_path) }

      it "skips duplicate records" do
        # First import
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        # Second import of same data
        importer2 = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer2.call

        expect(importer2.import_stats[:skipped]).to eq(1)
        expect(importer2.import_stats[:imported]).to eq(0)
      end
    end

    context "with invalid date" do
      let(:csv_content) do
        <<~CSV
          Date,Open,High,Low,Close,Volume
          invalid-date,100.0,105.0,95.0,102.0,1000000
        CSV
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { File.delete(file_path) if File.exist?(file_path) }

      it "skips rows with invalid dates" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Stock.find_by(symbol: symbol)
        expect(stock.stock_values.count).to eq(0)
      end
    end

    context "with missing file" do
      it "raises error for nonexistent file" do
        importer = described_class.new(
          file_path: "/nonexistent/path.csv",
          symbol: symbol,
          name: name,
          category: category
        )

        expect { importer.call }.to raise_error(StandardError)
      end
    end

    context "with missing required columns" do
      let(:csv_content) do
        <<~CSV
          Date,Volume
          2024-01-01,1000000
        CSV
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { File.delete(file_path) if File.exist?(file_path) }

      it "raises ArgumentError for missing columns" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )

        expect { importer.call }.to raise_error(ArgumentError)
      end
    end

    context "with dividends and stock splits" do
      let(:csv_content) do
        <<~CSV
          Date,Open,High,Low,Close,Volume,Dividends,Stock Splits
          2024-01-01,100.0,105.0,95.0,102.0,1000000,0.5,2.0
        CSV
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { File.delete(file_path) if File.exist?(file_path) }

      it "imports dividends and stock splits" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Stock.find_by(symbol: symbol)
        value = stock.stock_values.first

        expect(value.dividends).to eq(0.5)
        expect(value.stock_splits).to eq(2.0)
      end
    end

    context "class method .call" do
      # Use valid OHLC values: low <= open/close <= high
      let(:csv_content) do
        <<~CSV
          Date,Open,High,Low,Close,Volume
          2024-01-01,100.0,110.0,90.0,105.0,1000000
        CSV
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { File.delete(file_path) if File.exist?(file_path) }

      it "works as a class method" do
        described_class.call(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )

        stock = Stock.find_by(symbol: symbol)
        expect(stock.stock_values.count).to eq(1)
      end
    end
  end

  describe "#default_column_mapping" do
    let(:file_path) { create_temp_csv("Date,Open,High,Low,Close,Volume\n2024-01-01,100,105,95,100,1000") }

    after { File.delete(file_path) if File.exist?(file_path) }

    it "includes mappings for various casing styles" do
      importer = described_class.new(
        file_path: file_path,
        symbol: symbol,
        name: name,
        category: category
      )

      mapping = importer.column_mapping

      # Check lowercase mappings
      expect(mapping["date"]).to eq("date")
      expect(mapping["open"]).to eq("open")

      # Check capitalized mappings
      expect(mapping["Date"]).to eq("date")
      expect(mapping["Open"]).to eq("open")

      # Check uppercase mappings
      expect(mapping["DATE"]).to eq("date")
      expect(mapping["OPEN"]).to eq("open")
    end
  end

  private

  def create_temp_csv(content)
    file = Tempfile.new(["stock_data", ".csv"])
    file.write(content)
    file.close
    file.path
  end
end
