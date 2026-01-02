# frozen_string_literal: true

module SymbolsNames
  extend ActiveSupport::Concern

  SYMBOLS_STOCK_NAMES = {
    "AAPL" => "Apple",
    "GOOG" => "Google",
    "MSFT" => "Microsoft",
    "AMZN" => "Amazon",
    "TSLA" => "Tesla",
    "NVDA" => "NVIDIA",
    "META" => "Meta",
    "TSM" => "Taiwan Semiconductor Manufacturing Company"
  }.freeze

  SYMBOLS_INDEX_NAMES = {
    "^GSPC" => "S&P 500",
    "^DJI" => "Dow Jones",
    "^IXIC" => "NASDAQ",
    "CAP.PA" => "Capgemini",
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
    "WTI" => "West Texas Intermediate"
  }.freeze

  SYMBOLS_INTEREST_RATES_NAMES = {
    "US10Y" => "US 10 Year Treasury",
    "US2Y" => "US 2 Year Treasury",
    "US5Y" => "US 5 Year Treasury",
    "US30Y" => "US 30 Year Treasury",
    "US1Y" => "US 1 Year Treasury"
  }.freeze

  SYMBOLS_BOND_NAMES = {
    "US10Y" => "US 10 Year Treasury",
    "US2Y" => "US 2 Year Treasury",
    "US5Y" => "US 5 Year Treasury",
    "US30Y" => "US 30 Year Treasury",
    "US1Y" => "US 1 Year Treasury"
  }.freeze
end
