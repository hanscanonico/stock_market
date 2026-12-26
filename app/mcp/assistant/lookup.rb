# frozen_string_literal: true

module Assistant
  # The assets that a user or their assistant names by symbol.
  module Lookup
    SUGGESTIONS = 3

    SYMBOL = { type: "string", minLength: 1, maxLength: 40,
               description: "A symbol as search_assets gives it, such as AAPL, BTC-USD or ^GSPC" }.freeze

    private

    def asset_named(typed)
      asset_with(typed) || raise(NotFound, unknown(typed.delete("\0")))
    end

    def asset_with(typed)
      symbol = typed.delete("\0").strip
      Asset.find_by_symbol(symbol) || Asset.find_by_symbol(SymbolsNames::Successors.current(symbol)) ||
        Asset.spelled_otherwise(symbol)
    end

    def unknown(symbol)
      closest = Assets::QuickSearch.new(symbol).assets.first(SUGGESTIONS)
      return I18n.t("assistant.unknown_symbol.alone", symbol: symbol) if closest.empty?

      names = closest.map { |asset| "#{asset.symbol} (#{asset.processed_name})" }
      I18n.t("assistant.unknown_symbol.with_closest", symbol: symbol, closest: names.join(", "))
    end
  end
end
