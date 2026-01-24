# frozen_string_literal: true

module SymbolsNames
  extend ActiveSupport::Concern

  # Class methods for category determination
  module ClassMethods
    def category_for_symbol(symbol)
      return "stock" if symbol.blank?

      return "index" if IndexNames::NAMES.key?(symbol)
      return "foreign_exchange" if ForeignExchangeNames::NAMES.key?(symbol)
      return "crypto" if CryptoNames::NAMES.key?(symbol)
      return "commodity" if CommodityNames::NAMES.key?(symbol)
      return "interest_rate" if InterestRateNames::NAMES.key?(symbol)
      return "bond" if BondNames::NAMES.key?(symbol)
      return "stock" if StockNames::NAMES.key?(symbol)

      # Fallback: detect by symbol pattern
      return "index" if symbol.start_with?("^")
      return "crypto" if symbol.include?("/") && symbol.match?(%r{(BTC|ETH|XRP|LTC|BCH|ADA|DOT|LINK|UNI|DOGE)/USD})
      return "foreign_exchange" if symbol.include?("/") && symbol.match?(%r{[A-Z]{3}/[A-Z]{3}})
      return "commodity" if symbol.match?(/^(XAU|XAG|XPT|XPD|WTI|BRENT)/)

      "stock" # default
    end

    def all_symbols_by_category
      {
        stock: StockNames::NAMES.keys,
        index: IndexNames::NAMES.keys,
        foreign_exchange: ForeignExchangeNames::NAMES.keys,
        crypto: CryptoNames::NAMES.keys,
        commodity: CommodityNames::NAMES.keys,
        interest_rate: InterestRateNames::NAMES.keys,
        bond: BondNames::NAMES.keys
      }
    end
  end
end
