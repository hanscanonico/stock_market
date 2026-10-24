# frozen_string_literal: true

# One insert_all instead of a FactoryBot loop, then fixes the counter and price caches callbacks would keep.
# The block may override OHLCV (not date/asset_id); high/low are clamped around open/close like the factory.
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
