# frozen_string_literal: true

module WatchlistPreloading
  extend ActiveSupport::Concern

  included do
    helper_method :watched?, :watchlist_item_id_for
  end

  def load_watched_items
    unless user_signed_in?
      @watched_keys = Set.new
      @watched_item_ids = {}
      return
    end

    items = current_user.watchlist_items.pluck(:id, :asset_type, :asset_id)
    @watched_keys = items.to_set { |_, type, id| "#{type}_#{id}" }
    @watched_item_ids = items.each_with_object({}) { |(item_id, type, id), h| h["#{type}_#{id}"] = item_id }
  end

  def watched?(asset)
    return false unless @watched_keys

    @watched_keys.include?(asset_watch_key(asset))
  end

  def watchlist_item_id_for(asset)
    return nil unless @watched_item_ids

    @watched_item_ids[asset_watch_key(asset)]
  end

  def asset_watch_key(asset)
    type = asset.is_a?(Assets::All) ? asset.asset_type : asset.class.name
    "#{type}_#{asset.id}"
  end
end
