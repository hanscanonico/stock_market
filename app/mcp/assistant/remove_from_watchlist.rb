# frozen_string_literal: true

module Assistant
  class RemoveFromWatchlist < Tool
    tool_name "remove_from_watchlist"
    title "Remove from the watchlist"
    description "Takes one asset off the user's watchlist on VantageLedger. add_to_watchlist puts it back."
    input_schema(properties: { symbol: SYMBOL }, required: ["symbol"])
    annotations(**WRITES, destructive_hint: true)

    def answer(symbol:)
      asset = asset_named(symbol)
      removed = user.watchlist_items.where(asset: asset).destroy_all
      { watchlist: removed.any? ? "removed" : "was not there", symbol: asset.symbol, name: asset.processed_name }
    end
  end
end
