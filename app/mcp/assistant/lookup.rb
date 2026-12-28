# frozen_string_literal: true

module Assistant
  # The assets that a user or their assistant names by symbol.
  module Lookup
    SUGGESTIONS = 3

    SYMBOL = { type: "string", minLength: 1, maxLength: 40,
               description: "A symbol as search_assets gives it, such as AAPL, BTC-USD or ^GSPC" }.freeze

    INDICATORS = IndicatorConfig::REGISTRY.keys.map(&:to_s).freeze

    private

    def asset_named(typed)
      asset_with(typed) || raise(NotFound, unknown(typed))
    end

    # The assets we have among +typed+, and the symbols that aren't one.
    def assets_among(typed)
      found = typed.index_with { |symbol| asset_with(symbol) }
      missing = found.select { |_symbol, asset| asset.nil? }.keys
      raise NotFound, unknown(missing.first) if missing.size == found.size

      [found.values.compact.uniq, missing]
    end

    def asset_with(typed)
      symbol = clean(typed)
      Asset.find_by_symbol(symbol) || Asset.find_by_symbol(SymbolsNames::Successors.current(symbol)) ||
        Asset.spelled_otherwise(symbol)
    end

    # PostgreSQL refuses a null character.
    def clean(typed) = typed.delete("\0").strip

    def unknown(typed)
      symbol = clean(typed)
      closest = Assets::QuickSearch.new(symbol).assets.first(SUGGESTIONS)
      return I18n.t("assistant.unknown_symbol.alone", symbol: symbol) if closest.empty?

      names = closest.map { |asset| "#{asset.symbol} (#{asset.processed_name})" }
      I18n.t("assistant.unknown_symbol.with_closest", symbol: symbol, closest: names.join(", "))
    end
  end
end
