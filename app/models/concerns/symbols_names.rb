# frozen_string_literal: true

module SymbolsNames
  extend ActiveSupport::Concern

  # Outer keys stay strings (the symbols); inner attribute keys are symbolized.
  def self.load_names(category)
    path = Rails.root.join("config/symbols/#{category}.yml")
    YAML.load_file(path)
        .transform_values { |attrs| attrs.transform_keys(&:to_sym).freeze }
        .freeze
  end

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
        etf: EtfNames::NAMES.keys
      }
    end

    def tracked_symbol?(symbol) = names_data_for_symbol(symbol).present?

    def translated_name(symbol)
      names_data_for_symbol(symbol)&.dig(:"name_#{I18n.locale}")
    end

    # What a sentence calls it, with the article that some need: "the CAC 40", "l'or".
    def name_in_text(symbol)
      names = names_data_for_symbol(symbol) || {}
      names[:"in_text_#{I18n.locale}"] || names[:in_text]
    end

    def translated_names
      all_symbols_by_category.values.flatten.index_with { |symbol| translated_name(symbol) }.compact
    end

    # What people call a company listed under another name, or two currencies: "EUR/USD".
    def nicknames
      all_symbols_by_category.values.flatten.index_with { |symbol| nickname(names_data_for_symbol(symbol)) }.compact
    end

    def fate_for(symbol)
      AssetFate.from_config(names_data_for_symbol(symbol)&.dig(:fate))
    end

    def symbols_with_fate
      all_symbols_by_category.values.flatten.select { |symbol| fate_for(symbol) }
    end

    # Left out of what an Arena strategy picks from, and open to an agent that names them (docs/adr/0022).
    def symbols_traded_by_name_only
      all_symbols_by_category.values.flatten.select { |symbol| names_data_for_symbol(symbol)[:arena] == "by_name" }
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

    def nickname(names)
      names[:aka] || names.values_at(:base_currency, :quote_currency).compact.join("/").presence
    end

    def category_from_names_lookup(symbol)
      names_lookup_table.find { |_cat, names| names.key?(symbol) }&.first
    end

    def names_lookup_table
      [
        ["etf", EtfNames::NAMES],
        ["index", IndexNames::NAMES],
        ["foreign_exchange", ForeignExchangeNames::NAMES],
        ["crypto", CryptoNames::NAMES],
        ["commodity", CommodityNames::NAMES],
        ["interest_rate", InterestRateNames::NAMES],
        ["stock", StockNames::NAMES]
      ]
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
      EtfNames::NAMES[symbol] ||
        StockNames::NAMES[symbol] ||
        IndexNames::NAMES[symbol] ||
        ForeignExchangeNames::NAMES[symbol] ||
        CryptoNames::NAMES[symbol] ||
        CommodityNames::NAMES[symbol] ||
        InterestRateNames::NAMES[symbol]
    end
  end
end
