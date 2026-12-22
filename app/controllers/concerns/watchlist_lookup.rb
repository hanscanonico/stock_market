# frozen_string_literal: true

module WatchlistLookup
  extend ActiveSupport::Concern

  included do
    helper_method :watchlist_item_id_for
  end

  private

  # Nil for an asset the signed-in user doesn't watch. At most one query a page, whatever its number of stars.
  def watchlist_item_id_for(asset)
    @watchlist_item_ids ||= current_user.watchlist_items.pluck(:asset_id, :id).to_h
    @watchlist_item_ids[asset.id]
  end
end
