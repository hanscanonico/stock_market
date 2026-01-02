# frozen_string_literal: true

namespace :data do
  desc "Import a comprehensive list of famous stocks and indexes"
  task import_bulk_stocks: :environment do
    category = ENV.fetch("CATEGORY", "all")
    dry_run = ENV.fetch("DRY_RUN", "false").downcase == "true"

    puts "=== Bulk Stock Import ==="
    puts "Category: #{category}"
    puts "Dry run: #{dry_run}"
    puts ""

    stocks_to_import = stocks_for_category(category)

    if stocks_to_import.empty?
      puts "❌ No stocks found for category '#{category}'"
      show_available_categories
      exit 1
    end

    puts "📊 Found #{stocks_to_import.length} stocks to import:"
    stocks_to_import.each_with_index do |stock, index|
      puts "  #{index + 1}. #{stock[:name]} (#{stock[:symbol]})"
    end
    puts ""

    if dry_run
      puts "🔍 Dry run mode - no actual imports will be performed"
      exit 0
    end

    # Confirm before proceeding
    unless ENV["FORCE"] == "true"
      puts "⚠️  This will import #{stocks_to_import.length} stocks."
      puts "To proceed without confirmation, use: FORCE=true rails data:import_bulk_stocks"

      # Check if we're in an interactive environment
      if $stdin.tty? && $stdin.respond_to?(:gets)
        puts "Continue? (y/N)"
        begin
          response = $stdin.gets.chomp.downcase
          unless %w[y yes Y].include?(response)
            puts "❌ Import cancelled"
            exit 0
          end
        rescue StandardError
          puts "❌ Import cancelled (interactive input not available)"
          exit 0
        end
      else
        puts "❌ Import cancelled (non-interactive environment detected)"
        puts "Use FORCE=true to import without confirmation"
        exit 0
      end
    end

    puts ""
    puts "🚀 Starting bulk import..."
    puts ""

    successful_imports = []
    failed_imports = []

    stocks_to_import.each_with_index do |stock, index|
      puts "[#{index + 1}/#{stocks_to_import.length}] Importing #{stock[:name]} (#{stock[:symbol]})..."

      begin
        # Set environment variables for the unified import task
        ENV["SYMBOL"] = stock[:symbol]
        ENV["NAME"] = stock[:name]
        ENV["DESCRIPTION"] = stock[:description]
        ENV["CATEGORY"] = map_bulk_category_to_enum(stock[:category]) if stock[:category]

        # Clear any previous mode setting to let it auto-detect
        ENV.delete("MODE")

        # Invoke the unified import task
        Rake::Task["data:import_stock"].invoke

        successful_imports << stock
        puts "✅ Successfully imported #{stock[:name]}"
      rescue StandardError => e
        failed_imports << { stock: stock, error: e.message }
        puts "❌ Failed to import #{stock[:name]}: #{e.message}"
      end

      # Reset the task to allow re-invocation
      Rake::Task["data:import_stock"].reenable
      ENV.delete("CATEGORY") # Clean up for next iteration

      puts ""
    end

    # Summary
    puts "=" * 60
    puts "📈 BULK IMPORT SUMMARY"
    puts "=" * 60
    puts "✅ Successful imports: #{successful_imports.length}"
    puts "❌ Failed imports: #{failed_imports.length}"
    puts "📊 Total processed: #{stocks_to_import.length}"
    puts ""

    if successful_imports.any?
      puts "✅ Successfully imported:"
      successful_imports.each do |stock|
        puts "  • #{stock[:name]} (#{stock[:symbol]})"
      end
      puts ""
    end

    if failed_imports.any?
      puts "❌ Failed imports:"
      failed_imports.each do |failure|
        puts "  • #{failure[:stock][:name]} (#{failure[:stock][:symbol]}): #{failure[:error]}"
      end
      puts ""
    end

    puts "🎉 Bulk import completed!"
  end

  private

  def map_bulk_category_to_enum(bulk_category)
    case bulk_category
    when "Index"
      "index"
    when "Cryptocurrency"
      "crypto"
    else
      "stock" # Technology, Finance, Healthcare, Consumer, Energy all map to stock
    end
  end

  def stocks_for_category(category)
    all_stocks = all_famous_stocks

    return all_stocks if category.downcase == "all"

    category_mapping = {
      "tech" => "Technology",
      "finance" => "Finance",
      "healthcare" => "Healthcare",
      "consumer" => "Consumer",
      "energy" => "Energy",
      "indexes" => "Index",
      "crypto" => "Cryptocurrency"
    }

    target_category = category_mapping[category.downcase]
    return [] unless target_category

    all_stocks.select { |stock| stock[:category] == target_category }
  end

  def all_famous_stocks # rubocop:disable Metrics/MethodLength
    [
      # Technology Giants
      { symbol: "AAPL", name: "Apple Inc.", index: "NASDAQ", category: "Technology",
        description: "Apple Inc. - Technology company" },
      { symbol: "MSFT", name: "Microsoft Corporation", index: "NASDAQ", category: "Technology",
        description: "Microsoft Corporation - Technology company" },
      { symbol: "GOOGL", name: "Alphabet Inc. Class A", index: "NASDAQ", category: "Technology",
        description: "Alphabet Inc. - Google parent company" },
      { symbol: "AMZN", name: "Amazon.com Inc.", index: "NASDAQ", category: "Technology",
        description: "Amazon.com Inc. - E-commerce and cloud computing" },
      { symbol: "META", name: "Meta Platforms Inc.", index: "NASDAQ", category: "Technology",
        description: "Meta Platforms Inc. - Social media company" },
      { symbol: "NVDA", name: "NVIDIA Corporation", index: "NASDAQ", category: "Technology",
        description: "NVIDIA Corporation - Graphics and AI chips" },
      { symbol: "TSLA", name: "Tesla Inc.", index: "NASDAQ", category: "Technology",
        description: "Tesla Inc. - Electric vehicles and clean energy" },
      { symbol: "NFLX", name: "Netflix Inc.", index: "NASDAQ", category: "Technology",
        description: "Netflix Inc. - Streaming service" },
      { symbol: "CRM", name: "Salesforce Inc.", index: "NYSE", category: "Technology",
        description: "Salesforce Inc. - Customer relationship management" },
      { symbol: "ADBE", name: "Adobe Inc.", index: "NASDAQ", category: "Technology",
        description: "Adobe Inc. - Creative software" },
      { symbol: "ORCL", name: "Oracle Corporation", index: "NYSE", category: "Technology",
        description: "Oracle Corporation - Database software" },
      { symbol: "INTC", name: "Intel Corporation", index: "NASDAQ", category: "Technology",
        description: "Intel Corporation - Semiconductor chips" },
      { symbol: "AMD", name: "Advanced Micro Devices", index: "NASDAQ", category: "Technology",
        description: "AMD - Semiconductor company" },
      { symbol: "UBER", name: "Uber Technologies Inc.", index: "NYSE", category: "Technology",
        description: "Uber Technologies Inc. - Ride sharing platform" },
      { symbol: "SNOW", name: "Snowflake Inc.", index: "NYSE", category: "Technology",
        description: "Snowflake Inc. - Cloud data platform" },

      # Finance
      { symbol: "JPM", name: "JPMorgan Chase & Co.", index: "NYSE", category: "Finance",
        description: "JPMorgan Chase & Co. - Investment banking" },
      { symbol: "BAC", name: "Bank of America Corporation", index: "NYSE", category: "Finance",
        description: "Bank of America Corporation - Banking services" },
      { symbol: "WFC", name: "Wells Fargo & Company", index: "NYSE", category: "Finance",
        description: "Wells Fargo & Company - Banking services" },
      { symbol: "GS", name: "Goldman Sachs Group Inc.", index: "NYSE", category: "Finance",
        description: "Goldman Sachs Group Inc. - Investment banking" },
      { symbol: "MS", name: "Morgan Stanley", index: "NYSE", category: "Finance",
        description: "Morgan Stanley - Investment banking" },
      { symbol: "C", name: "Citigroup Inc.", index: "NYSE", category: "Finance",
        description: "Citigroup Inc. - Banking services" },
      { symbol: "AXP", name: "American Express Company", index: "NYSE", category: "Finance",
        description: "American Express Company - Credit cards" },
      { symbol: "V", name: "Visa Inc.", index: "NYSE", category: "Finance",
        description: "Visa Inc. - Payment processing" },
      { symbol: "MA", name: "Mastercard Inc.", index: "NYSE", category: "Finance",
        description: "Mastercard Inc. - Payment processing" },

      # Healthcare
      { symbol: "JNJ", name: "Johnson & Johnson", index: "NYSE", category: "Healthcare",
        description: "Johnson & Johnson - Pharmaceutical company" },
      { symbol: "PFE", name: "Pfizer Inc.", index: "NYSE", category: "Healthcare",
        description: "Pfizer Inc. - Pharmaceutical company" },
      { symbol: "UNH", name: "UnitedHealth Group Inc.", index: "NYSE", category: "Healthcare",
        description: "UnitedHealth Group Inc. - Health insurance" },
      { symbol: "ABBV", name: "AbbVie Inc.", index: "NYSE", category: "Healthcare",
        description: "AbbVie Inc. - Pharmaceutical company" },
      { symbol: "MRK", name: "Merck & Co. Inc.", index: "NYSE", category: "Healthcare",
        description: "Merck & Co. Inc. - Pharmaceutical company" },
      { symbol: "TMO", name: "Thermo Fisher Scientific Inc.", index: "NYSE", category: "Healthcare",
        description: "Thermo Fisher Scientific Inc. - Scientific instruments" },

      # Consumer
      { symbol: "KO", name: "The Coca-Cola Company", index: "NYSE", category: "Consumer",
        description: "The Coca-Cola Company - Beverages" },
      { symbol: "PEP", name: "PepsiCo Inc.", index: "NASDAQ", category: "Consumer",
        description: "PepsiCo Inc. - Food and beverages" },
      { symbol: "WMT", name: "Walmart Inc.", index: "NYSE", category: "Consumer",
        description: "Walmart Inc. - Retail chain" },
      { symbol: "PG", name: "Procter & Gamble Co.", index: "NYSE", category: "Consumer",
        description: "Procter & Gamble Co. - Consumer goods" },
      { symbol: "NKE", name: "Nike Inc.", index: "NYSE", category: "Consumer",
        description: "Nike Inc. - Athletic apparel" },
      { symbol: "MCD", name: "McDonald's Corporation", index: "NYSE", category: "Consumer",
        description: "McDonald's Corporation - Fast food" },
      { symbol: "SBUX", name: "Starbucks Corporation", index: "NASDAQ", category: "Consumer",
        description: "Starbucks Corporation - Coffee chain" },

      # Energy
      { symbol: "XOM", name: "Exxon Mobil Corporation", index: "NYSE", category: "Energy",
        description: "Exxon Mobil Corporation - Oil and gas" },
      { symbol: "CVX", name: "Chevron Corporation", index: "NYSE", category: "Energy",
        description: "Chevron Corporation - Oil and gas" },
      { symbol: "COP", name: "ConocoPhillips", index: "NYSE", category: "Energy",
        description: "ConocoPhillips - Oil and gas" },

      # Major Market Indexes
      { symbol: "^GSPC", name: "S&P 500", index: "S&P 500", category: "Index",
        description: "S&P 500 Index (Price Return)" },
      { symbol: "^SP500TR", name: "S&P 500 with dividends reinvested", index: "S&P 500", category: "Index",
        description: "S&P 500 Total Return Index (with dividends reinvested)" },
      { symbol: "^DJI", name: "Dow Jones Industrial Average", index: "Dow Jones", category: "Index",
        description: "Dow Jones Industrial Average" },
      { symbol: "^IXIC", name: "NASDAQ Composite", index: "NASDAQ", category: "Index",
        description: "NASDAQ Composite Index" },
      { symbol: "^RUT", name: "Russell 2000", index: "Russell", category: "Index", description: "Russell 2000 Index" },
      { symbol: "^VIX", name: "CBOE Volatility Index", index: "CBOE", category: "Index",
        description: "CBOE Volatility Index" },

      # International Stocks
      { symbol: "ASML.AS", name: "ASML Holding N.V.", index: "Euronext Amsterdam", category: "Technology",
        description: "ASML Holding N.V. - Semiconductor equipment" },
      { symbol: "TSM", name: "Taiwan Semiconductor", index: "NYSE", category: "Technology",
        description: "Taiwan Semiconductor - Semiconductor foundry" },
      { symbol: "BABA", name: "Alibaba Group", index: "NYSE", category: "Technology",
        description: "Alibaba Group - E-commerce platform" },
      { symbol: "CAP.PA", name: "Capgemini SE", index: "Euronext Paris", category: "Technology",
        description: "Capgemini SE - IT consulting" },

      # Cryptocurrency-related
      { symbol: "COIN", name: "Coinbase Global Inc.", index: "NASDAQ", category: "Cryptocurrency",
        description: "Coinbase Global Inc. - Cryptocurrency exchange" },
      { symbol: "MSTR", name: "MicroStrategy Inc.", index: "NASDAQ", category: "Cryptocurrency",
        description: "MicroStrategy Inc. - Bitcoin holding company" }
    ]
  end

  def show_available_categories
    puts ""
    puts "Available categories:"
    puts "  all        - All stocks and indexes (#{all_famous_stocks.length} total)"
    puts "  tech       - Technology companies"
    puts "  finance    - Financial services"
    puts "  healthcare - Healthcare and pharmaceuticals"
    puts "  consumer   - Consumer goods and services"
    puts "  energy     - Energy and oil companies"
    puts "  indexes    - Market indexes"
    puts "  crypto     - Cryptocurrency-related stocks"
    puts ""
    puts "Usage examples:"
    puts "  CATEGORY=tech rails data:import_bulk_stocks"
    puts "  CATEGORY=indexes rails data:import_bulk_stocks"
    puts "  CATEGORY=all rails data:import_bulk_stocks"
  end
end

# Convenience tasks for specific categories
namespace :data do
  desc "Import all technology stocks (convenience task)"
  task import_tech_stocks: :environment do
    ENV["CATEGORY"] = "tech"
    Rake::Task["data:import_bulk_stocks"].invoke
  end

  desc "Import all market indexes (convenience task)"
  task import_indexes: :environment do
    ENV["CATEGORY"] = "indexes"
    Rake::Task["data:import_bulk_stocks"].invoke
  end

  desc "Import all finance stocks (convenience task)"
  task import_finance_stocks: :environment do
    ENV["CATEGORY"] = "finance"
    Rake::Task["data:import_bulk_stocks"].invoke
  end

  desc "Import all healthcare stocks (convenience task)"
  task import_healthcare_stocks: :environment do
    ENV["CATEGORY"] = "healthcare"
    Rake::Task["data:import_bulk_stocks"].invoke
  end

  desc "Import all consumer stocks (convenience task)"
  task import_consumer_stocks: :environment do
    ENV["CATEGORY"] = "consumer"
    Rake::Task["data:import_bulk_stocks"].invoke
  end
end
