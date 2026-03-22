# frozen_string_literal: true

module WatchlistHelper
  def watchlist_frame_id(asset)
    type = asset.is_a?(AllAsset) ? asset.asset_type : asset.class.name
    "watchlist_toggle_#{type}_#{asset.id}"
  end
end
