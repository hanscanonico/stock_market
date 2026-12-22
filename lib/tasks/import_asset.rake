# frozen_string_literal: true

COMPANY_SYMBOLS = {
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
}.freeze

namespace :data do
  desc "Import asset data - unified task for all import scenarios"
  task import_asset: :environment do
    company_name = ENV.fetch("COMPANY", nil).presence
    symbol = ENV.fetch("SYMBOL", nil)
    name = ENV.fetch("NAME", nil)
    csv_file = ENV.fetch("CSV_FILE", nil)
    description = ENV.fetch("DESCRIPTION", nil)
    category = ENV.fetch("CATEGORY", nil)
    mode = ENV.fetch("MODE", "auto") # auto, full, incremental, csv
    dry_run = ENV.fetch("DRY_RUN", "false").downcase == "true"

    if company_name
      puts "=== Automatic Company Import: #{company_name} ==="
      symbol = find_stock_symbol(company_name)
      unless symbol
        report_unmatched_company(company_name)
        exit 1
      end
      puts "✅ Found stock symbol: #{symbol}"
      puts "   Stored name: #{Asset.find_by_symbol(symbol)&.name || '(none, new asset)'}"
      mode = determine_import_mode(symbol)
    elsif csv_file
      unless symbol && name
        puts "❌ CSV_FILE requires SYMBOL and NAME parameters"
        puts "Usage: CSV_FILE=file.csv SYMBOL=symbol NAME='Asset Name' rails data:import_asset"
        exit 1
      end
      mode = "csv"
    elsif symbol
      mode = determine_import_mode(symbol)
    else
      show_usage
      exit 1
    end

    name ||= Asset.find_by_symbol(symbol)&.name || company_name || symbol
    description ||= "#{name} (#{symbol})"

    if dry_run
      detected_category = category || Asset.determine_category(symbol)
      puts "🔍 DRY RUN MODE - Preview only"
      puts "=" * 50
      puts "Asset Details:"
      puts "  Symbol: #{symbol}"
      puts "  Name: #{name}"
      puts "  Description: #{description}"
      puts "  Category: #{detected_category} #{category ? '(manual)' : '(auto-detected)'}"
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

    case mode
    when "full", "incremental"
      puts(mode == "full" ? "🆕 New asset - downloading all historical data..." : "🔄 Fetching latest data...")
      sync_asset(symbol, name, description, category)
    when "csv"
      puts "📊 Importing from CSV file..."
      run_csv_import(csv_file, symbol, name, description, category)
    end

    puts "✅ Import completed successfully!"
    puts "💡 For future updates, run: SYMBOL='#{symbol}' rails data:import_asset"
  end

  private

  def show_usage
    puts "Usage options:"
    puts ""
    puts "1. Company name (auto-detect symbol and mode):"
    puts "   COMPANY='Apple Inc.' rails data:import_asset"
    puts ""
    puts "2. Direct symbol import:"
    puts "   SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset"
    puts ""
    puts "3. CSV file import:"
    puts "   CSV_FILE=aapl_data.csv SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset"
    puts ""
    puts "4. Force full import:"
    puts "   SYMBOL=AAPL NAME='Apple Inc.' MODE=full rails data:import_asset"
    puts ""
    puts "5. Force incremental import:"
    puts "   SYMBOL=AAPL NAME='Apple Inc.' MODE=incremental rails data:import_asset"
    puts ""
    puts "Optional parameters:"
    puts "  DESCRIPTION='Custom description' - Override description"
    puts "  CATEGORY='#{Asset::CATEGORIES.join('|')}'"
    puts "    Override category (auto-detected if not provided)"
    puts "  DRY_RUN=true - Preview mode (no actual imports)"
    puts ""
    puts "Dry run examples:"
    puts "  DRY_RUN=true COMPANY='Apple Inc.' rails data:import_asset"
    puts "  DRY_RUN=true SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset"
  end

  def find_stock_symbol(company_name)
    return COMPANY_SYMBOLS[company_name] if COMPANY_SYMBOLS[company_name]

    named = Asset.where("LOWER(name) = LOWER(?)", company_name).limit(2).pluck(:symbol)
    named.first if named.one?
  end

  def report_unmatched_company(company_name)
    candidates = Asset.where("name ILIKE ?", "%#{Asset.sanitize_sql_like(company_name)}%")
                      .order(:symbol).limit(10).pluck(:symbol, :name)
    if candidates.empty?
      puts "❌ Could not find stock symbol for '#{company_name}'"
      puts "Run again with SYMBOL=<the company's ticker>."
    else
      puts "❌ No single stored asset is named '#{company_name}'. Names that contain it:"
      candidates.each { |symbol, name| puts "#{symbol}  #{name}" }
      puts "If one of them is the company, run again with its SYMBOL. Otherwise use the company's own ticker."
    end
  end

  def determine_import_mode(symbol)
    existing_asset = Asset.find_by_symbol(symbol)
    if existing_asset
      puts "📊 Asset already exists in database with #{existing_asset.asset_values.count} records"
      puts "📅 Latest date: #{existing_asset.latest_asset_value&.date&.strftime('%Y-%m-%d') || 'No data'}"
      "incremental"
    else
      puts "🆕 New asset detected"
      "full"
    end
  end

  def run_csv_import(csv_file, symbol, name, description, category = nil)
    puts "📊 Importing #{name} (#{symbol}) from #{csv_file}..."
    sync_asset(symbol, name, description, category,
               price_source: PriceSources::CsvFileService.new(Rails.root.join(csv_file)), history: :merge)
  end

  def sync_asset(symbol, name, description, category, price_source: Assets::SyncService.price_source,
                 history: :reread)
    category ||= Asset.determine_category(symbol)
    outcome = { symbol: symbol, name: name, category: category, price_source: price_source }
    begin
      asset = Assets::SyncService.call(symbol: symbol, name: name, category: category, description: description,
                                       price_source: price_source, history: history)
      Assets::SyncOutcomeService.call(**outcome, asset: asset)
      puts "✅ Import completed!"
    rescue StandardError => e
      Assets::SyncOutcomeService.call(**outcome, error: e)
      puts "❌ Error during import: #{e.message}"
      exit 1
    end
  end
end
