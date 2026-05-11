# frozen_string_literal: true

module WatchlistPreloading
  extend ActiveSupport::Concern

  included do
    helper_method :watched?, :watchlist_item_id_for
  end

  def load_watched_items
    unless user_signed_in?
      @watched_asset_ids = Set.new
      @watched_item_ids = {}
      return
    end

    items = current_user.watchlist_items.pluck(:id, :asset_id)
    @watched_asset_ids = items.to_set(&:second)
    @watched_item_ids = items.each_with_object({}) { |(item_id, aid), h| h[aid] = item_id }
  end

  def watched?(asset)
    return false unless @watched_asset_ids

    @watched_asset_ids.include?(asset_record_id(asset))
  end

  def watchlist_item_id_for(asset)
    return nil unless @watched_item_ids

    @watched_item_ids[asset_record_id(asset)]
  end

  include AssetIdentity
end
