# frozen_string_literal: true

module CachedUntilStockSync
  include CachedRead

  private

  # A sync moves the stocks to the new session one by one, so nothing read during one is ever served from the cache.
  def cache_until_stock_sync(namespace, *discriminators, skip_store_if: nil, &)
    cache_read(namespace, Assets::UsSession.last_sync_finished_at&.to_i, *discriminators,
               skip_store_if: ->(value) { skip_store_if&.call(value) || Assets::UsSession.syncing? }, &)
  end
end
