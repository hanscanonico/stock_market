# frozen_string_literal: true

module Assistant
  class SearchAssets < Tool
    tool_name "search_assets"
    title "Find an asset"
    description "Finds stocks, ETFs, indexes, currencies, cryptocurrencies, commodities and interest rates by name " \
                "or symbol. Returns the closest, with the symbols that the other tools take and their newest prices."
    input_schema(
      properties: { query: { type: "string", minLength: 1, maxLength: 100, description: "A name or a symbol" } },
      required: ["query"]
    )
    annotations(**READS)

    def answer(query:)
      search = Assets::QuickSearch.new(clean(query))
      found = facts_of(search.assets, wait: false).map(&:brief)
      search.guessed? ? { assets: [], did_you_mean: found } : { assets: found }
    end
  end
end
