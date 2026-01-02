# frozen_string_literal: true

module SymbolsNames
  extend ActiveSupport::Concern

  require_relative "symbols_names/stock_names"
  require_relative "symbols_names/index_names"
  require_relative "symbols_names/foreign_exchange_names"
  require_relative "symbols_names/crypto_names"
  require_relative "symbols_names/commodity_names"
  require_relative "symbols_names/interest_rate_names"
  require_relative "symbols_names/bond_names"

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
