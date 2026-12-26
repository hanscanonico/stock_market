# frozen_string_literal: true

module Assistant
  class GetWatchlist < Tool
    MOST = 100

    tool_name "get_watchlist"
    title "Read the watchlist"
    description "The assets on the user's watchlist, with their newest prices and changes since the previous close."
    annotations(**READS)

    def answer
      assets = Asset.where(id: user.watchlist_items.select(:asset_id)).in_name_order
      { total: assets.size, note: (I18n.t("assistant.only_first", count: MOST) if assets.size > MOST),
        assets: facts_of(assets.first(MOST)).map(&:brief) }.compact
    end
  end
end
