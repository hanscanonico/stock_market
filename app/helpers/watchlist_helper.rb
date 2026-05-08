# frozen_string_literal: true

module WatchlistHelper
  def watchlist_frame_id(asset)
    type = (asset.is_a?(Assets::All) ? asset.asset_type : asset.class.name).gsub("::", "_")
    "watchlist_toggle_#{type}_#{asset.id}"
  end
end
