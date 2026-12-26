# frozen_string_literal: true

module Assistant
  class GetAsset < Tool
    tool_name "get_asset"
    title "Price and performance of an asset"
    description "The newest price of one asset with its date or time, its change since the previous close, the " \
                "lowest and highest close of the last year, and its returns from one week to ten years."
    input_schema(properties: { symbol: SYMBOL }, required: ["symbol"])
    annotations(**READS)

    def answer(symbol:) = facts_of([asset_named(symbol)]).sole.full
  end
end
