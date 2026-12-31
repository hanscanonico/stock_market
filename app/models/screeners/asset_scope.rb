# frozen_string_literal: true

module Screeners
  # Shared by Screeners::IndexPage and the daily saved-screener run so one fingerprint always
  # describes one scan.
  module AssetScope
    WATCHLIST = "watchlist"
    CHOICES = ["all", WATCHLIST, *Asset::CATEGORIES].freeze

    # The last bars of a company bought out, or of a symbol whose prices stopped, would match the same screens forever.
    def self.for(category, user: nil)
      scope = Asset.still_quoted.recently_priced.where(asset_values_count: 2..)
      case category
      when "all"     then scope
      when WATCHLIST then scope.where(id: WatchlistItem.where(user: user).select(:asset_id))
      else                scope.by_type(category)
      end
    end
  end
end
