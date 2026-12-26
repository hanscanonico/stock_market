# frozen_string_literal: true

module Assistant
  class CompareAssets < Tool
    MOST = 5

    tool_name "compare_assets"
    title "Compare assets"
    description "The figures of get_asset for two to five assets side by side: prices, one-year ranges, and returns " \
                "from one week to ten years. Each asset is counted in its own currency."
    input_schema(properties: { symbols: { type: "array", minItems: 2, maxItems: MOST, items: SYMBOL } },
                 required: ["symbols"])
    annotations(**READS)

    def answer(symbols:)
      found = symbols.index_with { |symbol| asset_with(symbol) }
      missing = found.select { |_symbol, asset| asset.nil? }.keys
      assets = found.values.compact.uniq
      return { assets: facts_of(assets).map(&:full), unknown_symbols: missing.presence }.compact if assets.many?

      raise NotFound, missing.any? ? unknown(missing.first.delete("\0")) : I18n.t("assistant.one_asset")
    end
  end
end
