# frozen_string_literal: true

module Screeners
  # Shared by Screeners::IndexPage and the nightly saved-screener run so one fingerprint always
  # describes one scan.
  module AssetScope
    WATCHLIST = "watchlist"
    CHOICES = ["all", WATCHLIST, *Asset::CATEGORIES].freeze

    # recently_priced: a retired symbol's frozen bars would otherwise match the same screens forever.
    def self.for(category, user: nil)
      scope = Asset.recently_priced.where(asset_values_count: 2..)
      case category
      when "all"     then scope
      when WATCHLIST then scope.where(id: WatchlistItem.where(user: user).select(:asset_id))
      else                scope.by_type(category)
      end
    end
  end
end
