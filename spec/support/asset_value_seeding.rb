# frozen_string_literal: true

# One insert instead of a FactoryBot loop, then fixes the counter and price caches callbacks would keep.
# The block may override OHLCV (not date/asset_id); high/low are clamped around open/close like the factory.
module AssetValueSeeding
  PRICE_FIELDS = %i[open high low close].freeze

  def seed_asset_values(asset, dates)
    now = Time.current.utc.iso8601(6)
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

    insert_values(rows) if rows.any?
    Asset.reset_counters(asset.id, :asset_values)
    asset.refresh_price_cache!
    asset.asset_values.order(:date)
  end

  private

  # About twice as fast as insert_all, which casts and quotes every value in Ruby.
  def insert_values(rows)
    price = Assets::PriceType.new
    rows = rows.map { |row| row.merge(row.slice(*PRICE_FIELDS).transform_values { price.cast(it) }) }
    columns = rows.first.keys.join(", ")
    Assets::Value.connection.exec_update(<<~SQL.squish, "Seed", [JSON.generate(rows)])
      INSERT INTO asset_values (#{columns})
      SELECT #{columns} FROM json_populate_recordset(NULL::asset_values, $1) ON CONFLICT DO NOTHING
    SQL
  end
end

RSpec.configure do |config|
  config.include AssetValueSeeding
end
