# frozen_string_literal: true

namespace :data do
  desc "Import stock data incrementally (only new data since last import)"
  task import_stock_incremental: :environment do
    symbol = ENV.fetch("SYMBOL", nil)
    name = ENV.fetch("NAME", nil)
    index = ENV.fetch("INDEX", nil)
    output_file = ENV.fetch("OUTPUT_FILE", nil)

    unless symbol
      puts "Usage: SYMBOL=^GSPC NAME='S&P 500' INDEX='S&P 500' rails data:import_stock_incremental"
      puts "Example: SYMBOL=AAPL NAME='Apple Inc.' INDEX='NASDAQ' rails data:import_stock_incremental"
      puts "Example: SYMBOL=^GSPC NAME='S&P 500' INDEX='S&P 500' rails data:import_stock_incremental"
      exit 1
    end

    puts "Starting incremental stock data import for #{symbol} (#{name})..."

    # Generate output filename if not provided
    output_file ||= "#{symbol.gsub(/[^a-zA-Z0-9]/, '_').downcase}_data_incremental.csv"

    # Check if Python script exists
    python_script = Rails.root.join("stock_data_incremental.py")
    unless File.exist?(python_script)
      puts "Error: Python script not found at #{python_script}"
      exit 1
    end

    # Run the Python script with virtual environment
    puts "Running Python script to fetch incremental data..."
    venv_python = Rails.root.join("venv/bin/python")
    result = if File.exist?(venv_python)
               system("#{venv_python} #{python_script} #{symbol} #{output_file}")
             else
               system("python #{python_script} #{symbol} #{output_file}")
             end

    unless result
      puts "Error: Python script failed to execute"
      exit 1
    end

    # Check if incremental CSV was created
    incremental_csv = Rails.root.join(output_file)
    unless File.exist?(incremental_csv)
      puts "No incremental data file created - database may be up to date"
      exit 0
    end

    # Import the incremental data using generic importer
    puts "Importing incremental data to database..."
    importer = StockImporters::StockImporter.new(
      file_path: incremental_csv,
      symbol: symbol,
      name: name || symbol,
      index: index,
      description: "#{name || symbol} (#{symbol}) - #{index || 'Stock'}"
    )

    begin
      importer.import
      puts "✅ Incremental import completed successfully!"

      # Clean up the incremental CSV file
      File.delete(incremental_csv)
      puts "Cleaned up temporary file: #{output_file}"
    rescue StandardError => e
      puts "❌ Error during import: #{e.message}"
      puts "Incremental data file preserved for debugging: #{output_file}"
      exit 1
    end
  end

  desc "Import stock data incrementally with verbose output"
  task import_stock_incremental_verbose: :environment do
    symbol = ENV.fetch("SYMBOL", nil)
    ENV.fetch("NAME", nil)
    ENV.fetch("INDEX", nil)

    unless symbol
      puts "Usage: SYMBOL=^GSPC NAME='S&P 500' INDEX='S&P 500' rails data:import_stock_incremental_verbose"
      exit 1
    end

    puts "=== Stock Incremental Import (Verbose) ==="

    # Show current database status
    stock = Stock.find_by(symbol: symbol)
    if stock
      latest_value = stock.latest_stock_value
      if latest_value
        puts "Current latest date in DB: #{latest_value.date.strftime('%Y-%m-%d')}"
        puts "Total records for #{symbol}: #{stock.stock_values.count}"
      else
        puts "#{symbol} stock exists but has no values"
      end
    else
      puts "No #{symbol} stock found in database"
    end

    puts "\n#{'=' * 50}"
    puts "Starting incremental import..."
    puts "=" * 50

    # Run the incremental import
    Rake::Task["data:import_stock_incremental"].invoke
  end

  # Convenience tasks for common stocks
  desc "Import S&P 500 data incrementally (convenience task)"
  task import_sp500_incremental: :environment do
    ENV["SYMBOL"] = "^GSPC"
    ENV["NAME"] = "S&P 500"
    ENV["INDEX"] = "S&P 500"
    Rake::Task["data:import_stock_incremental"].invoke
  end

  desc "Import Apple (AAPL) data incrementally (convenience task)"
  task import_aapl_incremental: :environment do
    ENV["SYMBOL"] = "AAPL"
    ENV["NAME"] = "Apple Inc."
    ENV["INDEX"] = "NASDAQ"
    Rake::Task["data:import_stock_incremental"].invoke
  end

  desc "Import Microsoft (MSFT) data incrementally (convenience task)"
  task import_msft_incremental: :environment do
    ENV["SYMBOL"] = "MSFT"
    ENV["NAME"] = "Microsoft Corporation"
    ENV["INDEX"] = "NASDAQ"
    Rake::Task["data:import_stock_incremental"].invoke
  end
end
