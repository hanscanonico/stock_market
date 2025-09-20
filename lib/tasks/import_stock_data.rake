# frozen_string_literal: true

namespace :data do
  desc "Import stock data from CSV file"
  task import_stock: :environment do
    csv_file = ENV.fetch("CSV_FILE", nil)
    symbol = ENV.fetch("SYMBOL", nil)
    name = ENV.fetch("NAME", nil)
    index = ENV.fetch("INDEX", nil)
    description = ENV.fetch("DESCRIPTION", nil)

    unless csv_file && symbol && name
      puts "Usage: CSV_FILE=filename.csv SYMBOL=symbol NAME='Stock Name' [INDEX='Index Name'] rails data:import_stock"
      puts "Example: CSV_FILE=sp500_data.csv SYMBOL=^GSPC NAME='S&P 500' INDEX='S&P 500' rails data:import_stock"
      puts "Example: CSV_FILE=aapl_data.csv SYMBOL=AAPL NAME='Apple Inc.' INDEX='NASDAQ' rails data:import_stock"
      exit 1
    end

    file_path = Rails.root.join(csv_file)

    unless File.exist?(file_path)
      puts "Error: CSV file not found at #{file_path}"
      exit 1
    end

    puts "Importing #{name} (#{symbol}) from #{csv_file}..."

    importer = StockImporters::StockImporter.new(
      file_path: file_path,
      symbol: symbol,
      name: name,
      index: index,
      description: description || "#{name} (#{symbol}) - #{index || 'Stock'}"
    )

    begin
      importer.import
      puts "✅ Import completed successfully!"
    rescue StandardError => e
      puts "❌ Error during import: #{e.message}"
      exit 1
    end
  end

  # Convenience tasks for common stocks
  desc "Import S&P 500 data from CSV (convenience task)"
  task import_sp500: :environment do
    ENV["CSV_FILE"] = "sp500_data.csv"
    ENV["SYMBOL"] = "^GSPC"
    ENV["NAME"] = "S&P 500"
    ENV["INDEX"] = "S&P 500"
    ENV["DESCRIPTION"] = "S&P 500 Index - Market capitalization-weighted index of 500 large-cap stocks"
    Rake::Task["data:import_stock"].invoke
  end

  desc "Import Apple (AAPL) data from CSV (convenience task)"
  task import_aapl: :environment do
    ENV["CSV_FILE"] = "aapl_data.csv"
    ENV["SYMBOL"] = "AAPL"
    ENV["NAME"] = "Apple Inc."
    ENV["INDEX"] = "NASDAQ"
    ENV["DESCRIPTION"] = "Apple Inc. - Technology company"
    Rake::Task["data:import_stock"].invoke
  end

  desc "Import Microsoft (MSFT) data from CSV (convenience task)"
  task import_msft: :environment do
    ENV["CSV_FILE"] = "msft_data.csv"
    ENV["SYMBOL"] = "MSFT"
    ENV["NAME"] = "Microsoft Corporation"
    ENV["INDEX"] = "NASDAQ"
    ENV["DESCRIPTION"] = "Microsoft Corporation - Technology company"
    Rake::Task["data:import_stock"].invoke
  end
end
