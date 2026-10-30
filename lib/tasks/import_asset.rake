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
    # Parse environment variables
    company_name = ENV.fetch("COMPANY", nil)
    symbol = ENV.fetch("SYMBOL", nil)
    name = ENV.fetch("NAME", nil)
    csv_file = ENV.fetch("CSV_FILE", nil)
    description = ENV.fetch("DESCRIPTION", nil)
    category = ENV.fetch("CATEGORY", nil)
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
        puts "Usage: CSV_FILE=file.csv SYMBOL=symbol NAME='Asset Name' rails data:import_asset"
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
    description ||= "#{name} (#{symbol})"

    # Show dry run preview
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

    # Execute import based on mode
    case mode
    when "full", "incremental"
      puts(mode == "full" ? "🆕 New asset - downloading all historical data..." : "🔄 Fetching latest data...")
      run_sync_import(symbol, name, description, category)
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
    puts "  CATEGORY='stock|index|crypto|foreign_exchange|commodity|interest_rate|bond'"
    puts "    Override category (auto-detected if not provided)"
    puts "  DRY_RUN=true - Preview mode (no actual imports)"
    puts ""
    puts "Dry run examples:"
    puts "  DRY_RUN=true COMPANY='Apple Inc.' rails data:import_asset"
    puts "  DRY_RUN=true SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset"
  end

  def find_stock_symbol(company_name)
    return COMPANY_SYMBOLS[company_name] if COMPANY_SYMBOLS[company_name]

    Asset.asset_classes.each do |klass|
      existing_asset = klass.find_by("name ILIKE ?", "%#{company_name}%")
      return existing_asset.symbol if existing_asset
    end

    nil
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

  def run_sync_import(symbol, name, description, category = nil)
    category ||= Asset.determine_category(symbol)
    asset = Assets::SingleSyncService.call(symbol: symbol, name: name, category: category)
    asset.update!(description: description) if description.present? && asset.description.blank?
    Assets::RecordSyncSuccessService.call(asset)
    puts "✅ Import completed!"
  rescue StandardError => e
    Assets::RecordSyncFailureService.call(symbol, category, e)
    puts "❌ Error during import: #{e.message}"
    exit 1
  end

  def run_csv_import(csv_file, symbol, name, description, category = nil)
    file_path = Rails.root.join(csv_file)

    puts "📊 Importing #{name} (#{symbol}) from #{csv_file}..."

    category ||= Asset.determine_category(symbol)
    importer = AssetImporters::AssetImporterService.new(
      file_path: file_path,
      symbol: symbol,
      name: name,
      description: description,
      category: category
    )

    begin
      result = importer.import
      stats = result[:import_stats]
      raise ArgumentError, "No usable rows in #{csv_file}" if (stats[:imported] + stats[:skipped]).zero?

      asset = result[:asset]
      asset.update_column(:last_synced_at, Time.current)
      Assets::RecordSyncSuccessService.call(asset)
      puts "✅ CSV import completed!"
    rescue StandardError => e
      Assets::RecordSyncFailureService.call(symbol, category, e)
      puts "❌ Error during import: #{e.message}"
      exit 1
    end
  end
end
