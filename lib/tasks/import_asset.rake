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

IMPORT_ACTIONS = {
  reread: "Re-read from 30 days before the newest stored bar (the full history if it has none, or if the source " \
          "revised one)",
  full: "Fetch the full history and replace the stored bars in its date range",
  merge: "Add or overwrite the rows of %<file>s",
  new: "Fetch the full history"
}.freeze

namespace :data do
  desc "Import asset data - unified task for all import scenarios"
  task import_asset: :environment do
    company_name, symbol, name, csv_file, description, category =
      %w[COMPANY SYMBOL NAME CSV_FILE DESCRIPTION CATEGORY].map { |key| ENV.fetch(key, nil).presence }
    mode = ENV.fetch("MODE", nil).presence || "auto"
    dry_run = ActiveModel::Type::Boolean.new.cast(ENV.fetch("DRY_RUN", nil))

    refuse("COMPANY goes alone, without SYMBOL or CSV_FILE") if company_name && (symbol || csv_file)
    refuse("Unknown MODE '#{mode}': use auto or full") unless %w[auto full].include?(mode)
    refuse("MODE=full re-reads the price source; a CSV_FILE only adds rows") if mode == "full" && csv_file
    if category && Asset::CATEGORIES.exclude?(category)
      refuse("Unknown CATEGORY '#{category}': use one of #{Asset::CATEGORIES.join(', ')}")
    end
    refuse("CSV_FILE requires SYMBOL and NAME") if csv_file && !(symbol && name)
    refuse("CSV_FILE #{csv_file} does not exist") if csv_file && !Rails.root.join(csv_file).exist?

    if company_name
      puts "=== Automatic Company Import: #{company_name} ==="
      symbol = find_stock_symbol(company_name)
      unless symbol
        report_unmatched_company(company_name)
        exit 1
      end
      puts "✅ Found stock symbol: #{symbol}"
      puts "   Stored name: #{Asset.find_by_symbol(symbol)&.name || '(none, new asset)'}"
    elsif !symbol
      show_usage
      exit 1
    end

    matches = Asset.where("UPPER(symbol) = ?", symbol.upcase)
    stored = matches.find_by(symbol: symbol) || matches.min_by(&:symbol)
    symbol = stored&.symbol || symbol.upcase
    if category && stored && category != stored.category
      refuse("#{symbol} is stored as a #{stored.category}; CATEGORY only applies to a new asset")
    end
    category ||= stored&.category
    report_stored(stored)
    name ||= stored&.name || company_name || symbol
    description ||= "#{name} (#{symbol})" unless stored
    history = { "auto" => csv_file ? :merge : :reread, "full" => :full }.fetch(mode)

    if dry_run
      puts "🔍 DRY RUN MODE - Preview only"
      puts "=" * 50
      puts "Asset Details:"
      puts "  Symbol: #{symbol}"
      puts "  Name: #{name}"
      puts "  Description: #{description || "#{stored.description.presence || 'none'} (kept)"}"
      puts "  Category: #{category || "#{Asset.category_for_symbol(symbol)} (auto-detected)"}"
      puts "  Mode: #{mode}"
      puts ""
      puts "Import Actions:"
      puts "  • #{stored ? "Update the stored #{symbol}" : 'Create a new asset'}"
      puts "  • #{format(IMPORT_ACTIONS.fetch(stored || csv_file ? history : :new), file: csv_file)}"
      puts ""
      puts "🔍 Dry run completed - no actual imports performed"
      puts "To execute the import, remove DRY_RUN"
      exit 0
    end

    price_source = csv_file ? PriceSources::CsvFileService.new(Rails.root.join(csv_file)) : Assets::SyncService.price_source
    sync_asset(symbol, name, description, category, price_source: price_source, history: history)

    puts "✅ Import completed successfully!"
    puts "💡 For future updates, run: SYMBOL='#{symbol}' rails data:import_asset"
  end

  private

  def show_usage
    puts "Usage options:"
    puts ""
    puts "1. Company name (auto-detect symbol), never with SYMBOL or CSV_FILE:"
    puts "   COMPANY='Apple Inc.' rails data:import_asset"
    puts ""
    puts "2. Direct symbol import (any case, matched to the stored symbol):"
    puts "   SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset"
    puts ""
    puts "3. CSV file import (adds or overwrites the file's rows):"
    puts "   CSV_FILE=aapl_data.csv SYMBOL=AAPL NAME='Apple Inc.' rails data:import_asset"
    puts ""
    puts "4. Re-read the whole history and replace the stored bars (not with CSV_FILE):"
    puts "   SYMBOL=AAPL MODE=full rails data:import_asset"
    puts ""
    puts "Optional parameters:"
    puts "  MODE=auto|full - auto (default) re-reads recent bars, or the whole history if needed"
    puts "  DESCRIPTION='Custom description' - Replaces the description (a stored asset keeps its own without it)"
    puts "  CATEGORY='#{Asset::CATEGORIES.join('|')}'"
    puts "    Category of a new asset (auto-detected if not provided)"
    puts "  DRY_RUN=true (or 1) - Preview mode (no actual imports)"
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

  def refuse(message)
    puts "❌ #{message}"
    exit 1
  end

  def report_stored(asset)
    return puts("🆕 New asset detected") unless asset

    puts "📊 Asset already exists in database with #{asset.asset_values.count} records"
    puts "📅 Latest date: #{asset.latest_asset_value&.date&.strftime('%Y-%m-%d') || 'No data'}"
  end

  def sync_asset(symbol, name, description, category, price_source:, history:)
    category ||= Asset.category_for_symbol(symbol)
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
