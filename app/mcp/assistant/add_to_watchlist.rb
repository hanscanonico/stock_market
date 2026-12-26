# frozen_string_literal: true

module Assistant
  class AddToWatchlist < Tool
    tool_name "add_to_watchlist"
    title "Add to the watchlist"
    description "Adds one asset to the user's watchlist on VantageLedger."
    input_schema(properties: { symbol: SYMBOL }, required: ["symbol"])
    annotations(**WRITES)

    def answer(symbol:)
      asset = asset_named(symbol)
      item = Watchlists::AddService.call(user: user, asset: asset)
      { watchlist: item.previously_new_record? ? "added" : "already there",
        asset: facts_of([asset], wait: false).sole.brief }
    end
  end
end
