# frozen_string_literal: true

require "rails_helper"
require "tempfile"

RSpec.describe AssetImporters::CsvImporterService do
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

      after { FileUtils.rm_f(file_path) }

      it "creates stock record" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Asset.find_by(symbol: symbol)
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

        stock = Asset.find_by(symbol: symbol)
        expect(stock.asset_values.count).to eq(2)
      end

      it "imports correct OHLCV values" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Asset.find_by(symbol: symbol)
        first_value = stock.asset_values.order(:date).first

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
        result = importer.call

        expect(result[:import_stats][:imported]).to eq(2)
        expect(result[:import_stats][:skipped]).to eq(0)
        expect(result[:import_stats][:errors]).to eq(0)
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

      after { FileUtils.rm_f(file_path) }

      it "handles uppercase headers" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Asset.find_by(symbol: symbol)
        expect(stock.asset_values.count).to eq(1)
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

      after { FileUtils.rm_f(file_path) }

      it "uses custom column mapping" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category,
          column_mapping: custom_mapping
        )
        importer.call

        stock = Asset.find_by(symbol: symbol)
        expect(stock.asset_values.count).to eq(1)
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

      after { FileUtils.rm_f(file_path) }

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
        result = importer2.call

        expect(result[:import_stats][:skipped]).to eq(1)
        expect(result[:import_stats][:imported]).to eq(0)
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

      after { FileUtils.rm_f(file_path) }

      it "skips rows with invalid dates" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Asset.find_by(symbol: symbol)
        expect(stock.asset_values.count).to eq(0)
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

      after { FileUtils.rm_f(file_path) }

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

    context "with rows that fail validation" do
      let(:csv_content) do
        <<~CSV
          Date,Open,High,Low,Close,Volume,Dividends,Stock Splits
          2024-01-01,100.0,105.0,95.0,102.0,1000000,0.0,0.0
          2024-01-02,N/A,108.0,100.0,107.0,1200000,0.0,0.0
          2024-01-03,102.0,108.0,100.0,-107.0,1200000,0.0,0.0
          2024-01-04,102.0,99.0,100.0,101.0,1200000,0.0,0.0
          2090-01-01,102.0,108.0,100.0,107.0,1200000,0.0,0.0
        CSV
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { FileUtils.rm_f(file_path) }

      it "rejects invalid rows and imports only the valid one" do
        result = described_class.call(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )

        stock = Asset.find_by(symbol: symbol)
        expect(stock.asset_values.pluck(:date)).to eq([Date.new(2024, 1, 1)])
        expect(result[:import_stats][:imported]).to eq(1)
        expect(result[:import_stats][:errors]).to eq(4)
      end

      it "does not coerce non-numeric prices to zero" do
        described_class.call(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )

        stock = Asset.find_by(symbol: symbol)
        expect(stock.asset_values.where(open: 0)).to be_empty
      end
    end

    context "with duplicate dates within the same file" do
      let(:csv_content) do
        <<~CSV
          Date,Open,High,Low,Close,Volume
          2024-01-01,100.0,110.0,90.0,105.0,1000000
          2024-01-01,101.0,111.0,91.0,106.0,1100000
        CSV
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { FileUtils.rm_f(file_path) }

      it "imports the first occurrence and counts the rest as skipped" do
        result = described_class.call(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )

        stock = Asset.find_by(symbol: symbol)
        expect(stock.asset_values.count).to eq(1)
        expect(stock.asset_values.first.close).to eq(105.0)
        expect(result[:import_stats][:imported]).to eq(1)
        expect(result[:import_stats][:skipped]).to eq(1)
      end
    end

    context "with rows where all OHLC values are empty" do
      let(:csv_content) do
        <<~CSV
          Date,Open,High,Low,Close,Volume,Dividends,Stock Splits
          2024-01-01,100.0,105.0,95.0,102.0,1000000,0.0,0.0
          2024-01-02,,,,, 2212100,0.0,0.0
        CSV
      end

      let(:file_path) { create_temp_csv(csv_content) }

      after { FileUtils.rm_f(file_path) }

      it "skips the nil-OHLC row and only imports the valid one" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Asset.find_by(symbol: symbol)
        expect(stock.asset_values.count).to eq(1)
        expect(stock.asset_values.first.date).to eq(Date.new(2024, 1, 1))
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

      after { FileUtils.rm_f(file_path) }

      it "imports dividends and stock splits" do
        importer = described_class.new(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )
        importer.call

        stock = Asset.find_by(symbol: symbol)
        value = stock.asset_values.first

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

      after { FileUtils.rm_f(file_path) }

      it "works as a class method" do
        described_class.call(
          file_path: file_path,
          symbol: symbol,
          name: name,
          category: category
        )

        stock = Asset.find_by(symbol: symbol)
        expect(stock.asset_values.count).to eq(1)
      end
    end
  end

  describe "asset creation" do
    let(:csv_content) do
      <<~CSV
        Date,Open,High,Low,Close,Volume
        2024-01-01,100.0,110.0,90.0,105.0,1000000
      CSV
    end
    let(:file_path) { create_temp_csv(csv_content) }

    after { FileUtils.rm_f(file_path) }

    it "finds existing asset instead of creating a new one" do
      existing = create(:stock, symbol: symbol, name: name)

      result = nil
      expect { result = described_class.call(file_path: file_path, symbol: symbol, name: name, category: category) }
        .not_to change(Asset, :count)
      expect(result[:asset]).to eq(existing)
    end

    it "sets currency from symbol on new assets" do
      result = described_class.call(file_path: file_path, symbol: "AAPL", name: "Apple Inc.", category: "stock")

      expect(result[:asset].currency).to eq("USD")
    end

    it "sets EUR currency for Paris-listed stocks" do
      result = described_class.call(file_path: file_path, symbol: "ACA.PA", name: "Crédit Agricole", category: "stock")

      expect(result[:asset].currency).to eq("EUR")
    end

    it "sets base_currency and quote_currency for forex pairs" do
      result = described_class.call(file_path: file_path, symbol: "EURUSD=X", name: "EUR/USD", category: "foreign_exchange")

      fx = result[:asset].assetable
      expect(fx.base_currency).to eq("EUR")
      expect(fx.quote_currency).to eq("USD")
    end

    it "does not overwrite currency on existing assets" do
      existing = create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "EUR")

      described_class.call(file_path: file_path, symbol: "AAPL", name: "Apple Inc.", category: "stock")

      expect(existing.reload.currency).to eq("EUR")
    end
  end

  describe "#default_column_mapping" do
    let(:file_path) { create_temp_csv("Date,Open,High,Low,Close,Volume\n2024-01-01,100,105,95,100,1000") }

    after { FileUtils.rm_f(file_path) }

    it "includes mappings for various casing styles" do
      importer = described_class.new(
        file_path: file_path,
        symbol: symbol,
        name: name,
        category: category
      )

      mapping = importer.send(:column_mapping)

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
    # Hold a reference for the life of the example — Tempfile unlinks its
    # backing file when garbage collected, and nothing else keeps it alive
    # once this method returns just the path string.
    (@temp_files ||= []) << file
    file.path
  end
end
