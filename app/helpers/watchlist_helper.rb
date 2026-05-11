# frozen_string_literal: true

module WatchlistHelper
  def watchlist_frame_id(asset)
    id = asset.is_a?(Asset) ? asset.id : asset.asset&.id
    raise ArgumentError, "Cannot build watchlist frame id: #{asset.class} has no associated Asset" if id.nil?

    "watchlist_toggle_#{id}"
  end
end
