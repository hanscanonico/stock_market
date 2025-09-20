# frozen_string_literal: true

namespace :data do
  desc "Import any company stock data automatically (download + import + no duplicates)"
  task import_company: :environment do
    company_name = ENV.fetch("COMPANY", nil)

    unless company_name
      puts "Usage: COMPANY='Company Name' rails data:import_company"
      puts ""
      puts "Examples:"
      puts "  COMPANY='Apple Inc.' rails data:import_company"
      puts "  COMPANY='Microsoft Corporation' rails data:import_company"
      puts "  COMPANY='Capgemini SE' rails data:import_company"
      puts "  COMPANY='Tesla Inc.' rails data:import_company"
      puts "  COMPANY='S&P 500' rails data:import_company"
      puts ""
      puts "The system will:"
      puts "  1. Find the stock symbol automatically"
      puts "  2. Download the data if not exists"
      puts "  3. Import only new data (no duplicates)"
      puts "  4. Set up for future incremental updates"
      exit 1
    end

    puts "=== Automatic Company Import: #{company_name} ==="

    # Step 1: Find or determine the stock symbol
    symbol = find_stock_symbol(company_name)
    unless symbol
      puts "❌ Could not find stock symbol for '#{company_name}'"
      puts "Please try with a more specific company name or check the symbol manually."
      exit 1
    end

    puts "✅ Found stock symbol: #{symbol}"

    # Step 2: Check if data already exists in database
    existing_stock = Stock.find_by(symbol: symbol)
    if existing_stock
      puts "📊 Stock already exists in database with #{existing_stock.stock_values.count} records"
      puts "📅 Latest date: #{existing_stock.latest_stock_value&.date&.strftime('%Y-%m-%d') || 'No data'}"

      # Use incremental import for existing stocks
      puts "🔄 Running incremental import to get latest data..."
      run_incremental_import(symbol, company_name)
    else
      puts "🆕 New stock - downloading all historical data..."
      run_full_import(symbol, company_name)
    end

    puts "✅ Import completed successfully!"
    puts "💡 For future updates, run: COMPANY='#{company_name}' rails data:import_company"
  end

  private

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

    # If still not found, ask user to provide symbol
    puts "❓ Company '#{company_name}' not found in common mappings."
    puts "Please provide the stock symbol manually:"
    puts "Usage: SYMBOL='SYMBOL' NAME='#{company_name}' rails data:import_company_with_symbol"
    nil
  end

  def run_full_import(symbol, company_name)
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
      name: company_name,
      index: determine_index(symbol),
      description: "#{company_name} (#{symbol}) - #{determine_index(symbol)}"
    )

    begin
      importer.import
      puts "✅ Full import completed!"
    rescue StandardError => e
      puts "❌ Error during import: #{e.message}"
      exit 1
    end
  end

  def run_incremental_import(symbol, company_name)
    # Generate filename
    output_file = "#{symbol.gsub(/[^a-zA-Z0-9]/, '_').downcase}_data_incremental.csv"

    # Download incremental data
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

    # Check if incremental CSV was created
    incremental_csv = Rails.root.join(output_file)
    unless File.exist?(incremental_csv)
      puts "✅ Database is already up to date - no new data needed"
      return
    end

    # Import incremental data
    puts "📊 Importing new data to database..."
    importer = StockImporters::StockImporter.new(
      file_path: incremental_csv,
      symbol: symbol,
      name: company_name,
      index: determine_index(symbol),
      description: "#{company_name} (#{symbol}) - #{determine_index(symbol)}"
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

# Additional task for manual symbol input
namespace :data do
  desc "Import company with manual symbol specification"
  task import_company_with_symbol: :environment do
    symbol = ENV.fetch("SYMBOL", nil)
    name = ENV.fetch("NAME", nil)

    unless symbol && name
      puts "Usage: SYMBOL='SYMBOL' NAME='Company Name' rails data:import_company_with_symbol"
      puts "Example: SYMBOL='CAP.PA' NAME='Capgemini SE' rails data:import_company_with_symbol"
      exit 1
    end

    puts "=== Manual Symbol Import: #{name} (#{symbol}) ==="

    # Check if stock already exists
    existing_stock = Stock.find_by(symbol: symbol)
    if existing_stock
      puts "📊 Stock already exists - running incremental import..."
      run_incremental_import(symbol, name)
    else
      puts "🆕 New stock - running full import..."
      run_full_import(symbol, name)
    end

    puts "✅ Import completed successfully!"
  end
end
