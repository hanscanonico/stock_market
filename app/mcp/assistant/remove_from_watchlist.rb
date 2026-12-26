# frozen_string_literal: true

module Assistant
  class RemoveFromWatchlist < Tool
    tool_name "remove_from_watchlist"
    title "Remove from the watchlist"
    description "Takes one asset off the user's watchlist on VantageLedger. add_to_watchlist puts it back."
    takes({ symbol: SYMBOL }, required: ["symbol"])
    annotations(**WRITES, destructive_hint: true)

    def answer(symbol:)
      asset = asset_named(symbol)
      removed = Watchlists::RemoveService.call(user: user, asset: asset)
      { watchlist: removed.any? ? "removed" : "was not there", **AssetFacts.identity(asset) }
    end
  end
end
