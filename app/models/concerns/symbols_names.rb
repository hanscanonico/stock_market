# frozen_string_literal: true

module SymbolsNames
  extend ActiveSupport::Concern

  SYMBOLS_STOCK_NAMES = {
    # Technology Giants
    "AAPL" => "Apple Inc.",
    "MSFT" => "Microsoft Corporation",
    "GOOGL" => "Alphabet Inc. Class A",
    "GOOG" => "Alphabet Inc. Class C",
    "AMZN" => "Amazon.com Inc.",
    "META" => "Meta Platforms Inc.",
    "NVDA" => "NVIDIA Corporation",
    "TSLA" => "Tesla Inc.",
    "NFLX" => "Netflix Inc.",
    "CRM" => "Salesforce Inc.",
    "ADBE" => "Adobe Inc.",
    "ORCL" => "Oracle Corporation",
    "INTC" => "Intel Corporation",
    "AMD" => "Advanced Micro Devices",
    "UBER" => "Uber Technologies Inc.",
    "SNOW" => "Snowflake Inc.",
    "TSM" => "Taiwan Semiconductor Manufacturing Company",
    "ASML.AS" => "ASML Holding N.V.",
    "BABA" => "Alibaba Group",
    "CAP.PA" => "Capgemini SE",
    # Finance
    "JPM" => "JPMorgan Chase & Co.",
    "BAC" => "Bank of America Corporation",
    "WFC" => "Wells Fargo & Company",
    "GS" => "Goldman Sachs Group Inc.",
    "MS" => "Morgan Stanley",
    "C" => "Citigroup Inc.",
    "AXP" => "American Express Company",
    "V" => "Visa Inc.",
    "MA" => "Mastercard Inc.",
    # Healthcare
    "JNJ" => "Johnson & Johnson",
    "PFE" => "Pfizer Inc.",
    "UNH" => "UnitedHealth Group Inc.",
    "ABBV" => "AbbVie Inc.",
    "MRK" => "Merck & Co. Inc.",
    "TMO" => "Thermo Fisher Scientific Inc.",
    # Consumer
    "KO" => "The Coca-Cola Company",
    "PEP" => "PepsiCo Inc.",
    "WMT" => "Walmart Inc.",
    "PG" => "Procter & Gamble Co.",
    "NKE" => "Nike Inc.",
    "MCD" => "McDonald's Corporation",
    "SBUX" => "Starbucks Corporation",
    # Energy
    "XOM" => "Exxon Mobil Corporation",
    "CVX" => "Chevron Corporation",
    "COP" => "ConocoPhillips",
    # Cryptocurrency-related
    "COIN" => "Coinbase Global Inc.",
    "MSTR" => "MicroStrategy Inc."
  }.freeze

  SYMBOLS_INDEX_NAMES = {
    "^GSPC" => "S&P 500",
    "^SP500TR" => "S&P 500 with dividends reinvested",
    "^DJI" => "Dow Jones Industrial Average",
    "^IXIC" => "NASDAQ Composite",
    "^RUT" => "Russell 2000",
    "^VIX" => "CBOE Volatility Index",
    "FTSE" => "FTSE 100",
    "CAC40" => "CAC 40",
    "DAX" => "DAX",
    "NIKKEI" => "Nikkei 225"
  }.freeze

  SYMBOLS_FOREIGN_EXCHANGE_NAMES = {
    "EUR/USD" => "Euro vs US Dollar",
    "USD/JPY" => "US Dollar vs Japanese Yen",
    "GBP/USD" => "British Pound vs US Dollar",
    "USD/CHF" => "US Dollar vs Swiss Franc",
    "USD/CAD" => "US Dollar vs Canadian Dollar",
    "USD/AUD" => "US Dollar vs Australian Dollar",
    "USD/NZD" => "US Dollar vs New Zealand Dollar"
  }.freeze

  SYMBOLS_CRYPTO_NAMES = {
    "BTC/USD" => "Bitcoin vs US Dollar",
    "ETH/USD" => "Ethereum vs US Dollar",
    "XRP/USD" => "Ripple vs US Dollar",
    "LTC/USD" => "Litecoin vs US Dollar",
    "BCH/USD" => "Bitcoin Cash vs US Dollar",
    "EOS/USD" => "EOS vs US Dollar"
  }.freeze

  SYMBOLS_COMMODITY_NAMES = {
    "XAU/USD" => "Gold vs US Dollar",
    "XAG/USD" => "Silver vs US Dollar",
    "XPD/USD" => "Palladium vs US Dollar",
    "XPT/USD" => "Platinum vs US Dollar",
    "WTI" => "West Texas Intermediate",
    "BRENT" => "Brent Crude Oil"
  }.freeze

  SYMBOLS_INTEREST_RATE_NAMES = {
    "US10Y" => "US 10 Year Treasury",
    "US2Y" => "US 2 Year Treasury",
    "US5Y" => "US 5 Year Treasury",
    "US30Y" => "US 30 Year Treasury",
    "US1Y" => "US 1 Year Treasury"
  }.freeze

  SYMBOLS_BOND_NAMES = {
    "US10Y" => "US 10 Year Treasury Bond",
    "US2Y" => "US 2 Year Treasury Bond",
    "US5Y" => "US 5 Year Treasury Bond",
    "US30Y" => "US 30 Year Treasury Bond",
    "US1Y" => "US 1 Year Treasury Bond"
  }.freeze

  # Class methods for category determination
  module ClassMethods
    def category_for_symbol(symbol)
      return "stock" if symbol.blank?

      return "index" if SYMBOLS_INDEX_NAMES.key?(symbol)
      return "foreign_exchange" if SYMBOLS_FOREIGN_EXCHANGE_NAMES.key?(symbol)
      return "crypto" if SYMBOLS_CRYPTO_NAMES.key?(symbol)
      return "commodity" if SYMBOLS_COMMODITY_NAMES.key?(symbol)
      return "interest_rate" if SYMBOLS_INTEREST_RATE_NAMES.key?(symbol)
      return "bond" if SYMBOLS_BOND_NAMES.key?(symbol)
      return "stock" if SYMBOLS_STOCK_NAMES.key?(symbol)

      # Fallback: detect by symbol pattern
      return "index" if symbol.start_with?("^")
      return "crypto" if symbol.include?("/") && symbol.match?(%r{(BTC|ETH|XRP|LTC|BCH|ADA|DOT|LINK|UNI|DOGE)/USD})
      return "foreign_exchange" if symbol.include?("/") && symbol.match?(%r{[A-Z]{3}/[A-Z]{3}})
      return "commodity" if symbol.match?(/^(XAU|XAG|XPT|XPD|WTI|BRENT)/)

      "stock" # default
    end

    def all_symbols_by_category
      {
        stock: SYMBOLS_STOCK_NAMES.keys,
        index: SYMBOLS_INDEX_NAMES.keys,
        foreign_exchange: SYMBOLS_FOREIGN_EXCHANGE_NAMES.keys,
        crypto: SYMBOLS_CRYPTO_NAMES.keys,
        commodity: SYMBOLS_COMMODITY_NAMES.keys,
        interest_rate: SYMBOLS_INTEREST_RATE_NAMES.keys,
        bond: SYMBOLS_BOND_NAMES.keys
      }
    end
  end
end
