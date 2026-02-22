# frozen_string_literal: true

module SymbolsNames
  extend ActiveSupport::Concern

  # Class methods for category determination
  module ClassMethods
    def category_for_symbol(symbol)
      return "stock" if symbol.blank?

      category_from_names_lookup(symbol) || category_from_symbol_pattern(symbol) || "stock"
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

    def currency_for_symbol(symbol)
      data = names_data_for_symbol(symbol)
      return { currency: "USD" } if data.nil?

      if data.key?(:base_currency)
        { base_currency: data[:base_currency], quote_currency: data[:quote_currency] }
      else
        { currency: data.fetch(:currency, "USD") }
      end
    end

    private

    def category_from_names_lookup(symbol)
      return "index" if IndexNames::NAMES.key?(symbol)
      return "foreign_exchange" if ForeignExchangeNames::NAMES.key?(symbol)
      return "crypto" if CryptoNames::NAMES.key?(symbol)
      return "commodity" if CommodityNames::NAMES.key?(symbol)
      return "interest_rate" if InterestRateNames::NAMES.key?(symbol)
      return "bond" if BondNames::NAMES.key?(symbol)

      "stock" if StockNames::NAMES.key?(symbol)
    end

    def category_from_symbol_pattern(symbol)
      return "index" if symbol.start_with?("^")
      return "crypto" if crypto_symbol?(symbol)
      return "foreign_exchange" if fx_symbol?(symbol)

      "commodity" if symbol.match?(/^(XAU|XAG|XPT|XPD|WTI|BRENT)/)
    end

    def crypto_symbol?(symbol)
      symbol.include?("/") && symbol.match?(%r{(BTC|ETH|XRP|LTC|BCH|ADA|DOT|LINK|UNI|DOGE)/USD})
    end

    def fx_symbol?(symbol)
      symbol.include?("/") && symbol.match?(%r{[A-Z]{3}/[A-Z]{3}})
    end

    def names_data_for_symbol(symbol)
      StockNames::NAMES[symbol] ||
        IndexNames::NAMES[symbol] ||
        ForeignExchangeNames::NAMES[symbol] ||
        CryptoNames::NAMES[symbol] ||
        CommodityNames::NAMES[symbol] ||
        InterestRateNames::NAMES[symbol] ||
        BondNames::NAMES[symbol]
    end
  end
end
