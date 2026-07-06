# frozen_string_literal: true

# Bulk-inserts Assets::Value rows for specs that need many days of history.
# A FactoryBot `create` loop pays a full model instantiation + validation +
# INSERT per row; `insert_all` does one INSERT for the whole batch, then we
# fix up the counter cache and price cache that the model's callbacks would
# otherwise maintain.
# The block may override any OHLCV attribute; `date` and `asset_id` come from
# the arguments and cannot be overridden. High/low are clamped to encompass
# open/close (as the factory's after(:build) hook would), so a block that sets
# only `close` still yields consistent OHLC rows.
#
# Returns the asset's values ordered by date ascending.
module AssetValueSeeding
  def seed_asset_values(asset, dates)
    now = Time.current
    rows = dates.each_with_index.map do |date, i|
      attrs = {
        open: 100.0,
        close: 100.0,
        high: 105.0,
        low: 95.0,
        volume: 1_000_000,
        dividends: 0.0,
        stock_splits: 0.0
      }
      attrs.merge!(yield(date, i)) if block_given?
      attrs[:high] = [attrs[:high], attrs[:open], attrs[:close]].max
      attrs[:low] = [attrs[:low], attrs[:open], attrs[:close]].min
      attrs.merge(asset_id: asset.id, date: date, created_at: now, updated_at: now)
    end

    Assets::Value.insert_all(rows)
    Asset.reset_counters(asset.id, :asset_values)
    asset.refresh_price_cache!
    asset.asset_values.order(:date).to_a
  end
end

RSpec.configure do |config|
  config.include AssetValueSeeding
end
