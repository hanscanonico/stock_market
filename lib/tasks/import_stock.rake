# frozen_string_literal: true

namespace :data do
  desc "Import stock data - unified task for all import scenarios"
  task import_stock: :environment do
    # Parse environment variables
    company_name = ENV.fetch("COMPANY", nil)
    symbol = ENV.fetch("SYMBOL", nil)
    name = ENV.fetch("NAME", nil)
    csv_file = ENV.fetch("CSV_FILE", nil)
    index = ENV.fetch("INDEX", nil)
    description = ENV.fetch("DESCRIPTION", nil)
    mode = ENV.fetch("MODE", "auto") # auto, full, incremental, csv
    dry_run = ENV.fetch("DRY_RUN", "false").downcase == "true"

    # Determine import mode and validate parameters
    if company_name
      # Mode 1: Company name (auto-detect symbol and mode)
      puts "=== Automatic Company Import: #{company_name} ==="
      symbol = find_stock_symbol(company_name)
      unless symbol
        puts "❌ Could not find stock symbol for '#{company_name}'"
        puts "Please try with a more specific company name or use SYMBOL parameter."
        exit 1
      end
      puts "✅ Found stock symbol: #{symbol}"
      name ||= company_name
      mode = determine_import_mode(symbol)
    elsif csv_file
      # Mode 2: CSV file import
      unless symbol && name
        puts "❌ CSV_FILE requires SYMBOL and NAME parameters"
        puts "Usage: CSV_FILE=file.csv SYMBOL=symbol NAME='Stock Name' rails data:import_stock"
        exit 1
      end
      mode = "csv"
    elsif symbol
      # Mode 3: Direct symbol import
      name ||= symbol
      mode = determine_import_mode(symbol)
    else
      # Show usage
      show_usage
      exit 1
    end

    # Set defaults
    index ||= determine_index(symbol)
    description ||= "#{name} (#{symbol}) - #{index}"

    # Show dry run preview
    if dry_run
      puts "🔍 DRY RUN MODE - Preview only"
      puts "=" * 50
      puts "Stock Details:"
      puts "  Symbol: #{symbol}"
      puts "  Name: #{name}"
      puts "  Index: #{index}"
      puts "  Description: #{description}"
      puts "  Mode: #{mode}"
      puts "  CSV File: #{csv_file}" if csv_file
      puts ""
      puts "Import Actions:"
      case mode
      when "full"
        puts "  • Download all historical data for #{symbol}"
        puts "  • Import data to database"
        puts "  • Create new stock record"
      when "incremental"
        puts "  • Download latest data since last import for #{symbol}"
        puts "  • Import only new data to database"
        puts "  • Update existing stock record"
      when "csv"
        puts "  • Import data from #{csv_file}"
        puts "  • Create or update stock record"
      end
      puts ""
      puts "🔍 Dry run completed - no actual imports performed"
      puts "To execute the import, remove DRY_RUN=true"
      exit 0
    end

    # Execute import based on mode
    case mode
    when "full"
      puts "🆕 New stock - downloading all historical data..."
      run_full_import(symbol, name, index, description)
    when "incremental"
      puts "🔄 Running incremental import to get latest data..."
      run_incremental_import(symbol, name, index, description)
    when "csv"
      puts "📊 Importing from CSV file..."
      run_csv_import(csv_file, symbol, name, index, description)
    end

    puts "✅ Import completed successfully!"
    puts "💡 For future updates, run: SYMBOL='#{symbol}' rails data:import_stock"
  end

  private

  def show_usage
    puts "Usage options:"
    puts ""
    puts "1. Company name (auto-detect symbol and mode):"
    puts "   COMPANY='Apple Inc.' rails data:import_stock"
    puts ""
    puts "2. Direct symbol import:"
    puts "   SYMBOL=AAPL NAME='Apple Inc.' rails data:import_stock"
    puts ""
    puts "3. CSV file import:"
    puts "   CSV_FILE=aapl_data.csv SYMBOL=AAPL NAME='Apple Inc.' rails data:import_stock"
    puts ""
    puts "4. Force full import:"
    puts "   SYMBOL=AAPL NAME='Apple Inc.' MODE=full rails data:import_stock"
    puts ""
    puts "5. Force incremental import:"
    puts "   SYMBOL=AAPL NAME='Apple Inc.' MODE=incremental rails data:import_stock"
    puts ""
    puts "Optional parameters:"
    puts "  INDEX='NASDAQ' - Override index detection"
    puts "  DESCRIPTION='Custom description' - Override description"
    puts "  DRY_RUN=true - Preview mode (no actual imports)"
    puts ""
    puts "Dry run examples:"
    puts "  DRY_RUN=true COMPANY='Apple Inc.' rails data:import_stock"
    puts "  DRY_RUN=true SYMBOL=AAPL NAME='Apple Inc.' rails data:import_stock"
  end

  def find_stock_symbol(company_name)
    # Common company mappings
    company_mappings = {
      "Apple Inc." => "AAPL",
      "Apple" => "AAPL",
      "Microsoft Corporation" => "MSFT",
      "Microsoft" => "MSFT",
      "Tesla Inc." => "TSLA",
      "Tesla" => "TSLA",
      "Amazon.com Inc." => "AMZN",
      "Amazon" => "AMZN",
      "Alphabet Inc." => "GOOGL",
      "Google" => "GOOGL",
      "Meta Platforms Inc." => "META",
      "Facebook" => "META",
      "Meta" => "META",
      "Netflix Inc." => "NFLX",
      "Netflix" => "NFLX",
      "NVIDIA Corporation" => "NVDA",
      "NVIDIA" => "NVDA",
      "Capgemini SE" => "CAP.PA",
      "Capgemini" => "CAP.PA",
      "S&P 500" => "^GSPC",
      "SP500" => "^GSPC",
      "Dow Jones" => "^DJI",
      "NASDAQ" => "^IXIC"
    }

    # Return mapped symbol if found
    return company_mappings[company_name] if company_mappings[company_name]

    # If not found in mappings, try to find in existing database
    existing_stock = Stock.find_by("name ILIKE ?", "%#{company_name}%")
    return existing_stock.symbol if existing_stock

    nil
  end

  def determine_import_mode(symbol)
    existing_stock = Stock.find_by(symbol: symbol)
    if existing_stock
      puts "📊 Stock already exists in database with #{existing_stock.stock_values.count} records"
      puts "📅 Latest date: #{existing_stock.latest_stock_value&.date&.strftime('%Y-%m-%d') || 'No data'}"
      "incremental"
    else
      puts "🆕 New stock detected"
      "full"
    end
  end

  def run_full_import(symbol, name, index, description)
    # Generate filename
    output_file = "#{symbol.gsub(/[^a-zA-Z0-9]/, '_').downcase}_data.csv"

    # Download data
    puts "📥 Downloading data for #{symbol}..."
    python_script = Rails.root.join("stock_data.py")
    venv_python = Rails.root.join("venv/bin/python")

    result = if File.exist?(venv_python)
               system("#{venv_python} #{python_script} #{symbol} #{output_file}")
             else
               system("python #{python_script} #{symbol} #{output_file}")
             end

    unless result
      puts "❌ Failed to download data for #{symbol}"
      exit 1
    end

    # Import data
    puts "📊 Importing data to database..."
    importer = StockImporters::StockImporter.new(
      file_path: Rails.root.join(output_file),
      symbol: symbol,
      name: name,
      index: index,
      description: description
    )

    begin
      importer.import
      puts "✅ Full import completed!"
    rescue StandardError => e
      puts "❌ Error during import: #{e.message}"
      exit 1
    end
  end

  def run_incremental_import(symbol, name, index, description)
    output_file = generate_incremental_filename(symbol)

    return unless download_incremental_data?(symbol, output_file)

    incremental_csv = Rails.root.join(output_file)
    return unless file_exists?(incremental_csv, "Database is already up to date - no new data needed")

    import_incremental_data(incremental_csv, symbol, name, index, description, output_file)
  end

  def generate_incremental_filename(symbol)
    "#{symbol.gsub(/[^a-zA-Z0-9]/, '_').downcase}_data_incremental.csv"
  end

  def download_incremental_data?(symbol, output_file)
    puts "📥 Downloading latest data for #{symbol}..."
    python_script = Rails.root.join("stock_data_incremental.py")
    venv_python = Rails.root.join("venv/bin/python")

    result = if File.exist?(venv_python)
               system("#{venv_python} #{python_script} #{symbol} #{output_file}")
             else
               system("python #{python_script} #{symbol} #{output_file}")
             end

    unless result
      puts "❌ Failed to download incremental data for #{symbol}"
      exit 1
    end

    true
  end

  def file_exists?(file_path, message)
    if File.exist?(file_path)
      true
    else
      puts "✅ #{message}"
      false
    end
  end

  def import_incremental_data(incremental_csv, symbol, name, index, description, output_file)
    puts "📊 Importing new data to database..."
    importer = StockImporters::StockImporter.new(
      file_path: incremental_csv,
      symbol: symbol,
      name: name,
      index: index,
      description: description
    )

    begin
      importer.import
      puts "✅ Incremental import completed!"

      # Clean up the incremental CSV file
      File.delete(incremental_csv)
      puts "🧹 Cleaned up temporary file"
    rescue StandardError => e
      puts "❌ Error during import: #{e.message}"
      puts "📁 Incremental data file preserved for debugging: #{output_file}"
      exit 1
    end
  end

  def run_csv_import(csv_file, symbol, name, index, description)
    file_path = Rails.root.join(csv_file)

    unless File.exist?(file_path)
      puts "❌ CSV file not found at #{file_path}"
      exit 1
    end

    puts "📊 Importing #{name} (#{symbol}) from #{csv_file}..."

    importer = StockImporters::StockImporter.new(
      file_path: file_path,
      symbol: symbol,
      name: name,
      index: index,
      description: description
    )

    begin
      importer.import
      puts "✅ CSV import completed!"
    rescue StandardError => e
      puts "❌ Error during import: #{e.message}"
      exit 1
    end
  end

  def determine_index(symbol)
    # Determine index based on symbol patterns
    case symbol
    when /^[A-Z]{1,4}$/
      "NASDAQ" # Most single ticker symbols are NASDAQ/NYSE
    when /^[A-Z]{1,4}\.PA$/
      "Euronext Paris"
    when /^[A-Z]{1,4}\.L$/
      "London Stock Exchange"
    when /^[A-Z]{1,4}\.T$/
      "Tokyo Stock Exchange"
    when /^\^/
      "Index" # Market indices
    else
      "Stock Exchange"
    end
  end
end

# Convenience tasks for common stocks
namespace :data do
  desc "Import Apple (AAPL) data (convenience task)"
  task import_aapl: :environment do
    ENV["SYMBOL"] = "AAPL"
    ENV["NAME"] = "Apple Inc."
    ENV["INDEX"] = "NASDAQ"
    ENV["DESCRIPTION"] = "Apple Inc. - Technology company"
    Rake::Task["data:import_stock"].invoke
  end

  desc "Import Microsoft (MSFT) data (convenience task)"
  task import_msft: :environment do
    ENV["SYMBOL"] = "MSFT"
    ENV["NAME"] = "Microsoft Corporation"
    ENV["INDEX"] = "NASDAQ"
    ENV["DESCRIPTION"] = "Microsoft Corporation - Technology company"
    Rake::Task["data:import_stock"].invoke
  end

  desc "Import S&P 500 data (convenience task)"
  task import_sp500: :environment do
    ENV["SYMBOL"] = "^GSPC"
    ENV["NAME"] = "S&P 500"
    ENV["INDEX"] = "S&P 500"
    ENV["DESCRIPTION"] = "S&P 500 Index"
    Rake::Task["data:import_stock"].invoke
  end

  desc "Import Tesla (TSLA) data (convenience task)"
  task import_tsla: :environment do
    ENV["SYMBOL"] = "TSLA"
    ENV["NAME"] = "Tesla Inc."
    ENV["INDEX"] = "NASDAQ"
    ENV["DESCRIPTION"] = "Tesla Inc. - Electric vehicle company"
    Rake::Task["data:import_stock"].invoke
  end
end
