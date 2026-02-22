# frozen_string_literal: true

class AddCurrencyToAllAssetsView < ActiveRecord::Migration[8.0]
  def up
    execute "DROP VIEW IF EXISTS all_assets"

    execute <<-SQL
      CREATE VIEW all_assets AS
        SELECT
          id, 'Stock' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM stocks
        UNION ALL
        SELECT
          id, 'Crypto' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM cryptos
        UNION ALL
        SELECT
          id, 'Index' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM indexes
        UNION ALL
        SELECT
          id, 'ForeignExchange' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM foreign_exchanges
        UNION ALL
        SELECT
          id, 'Commodity' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM commodities
        UNION ALL
        SELECT
          id, 'InterestRate' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM interest_rates
        UNION ALL
        SELECT
          id, 'Bond' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM bonds
    SQL
  end

  def down
    execute "DROP VIEW IF EXISTS all_assets"

    execute <<-SQL
      CREATE VIEW all_assets AS
        SELECT
          id, 'Stock' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        FROM stocks
        UNION ALL
        SELECT
          id, 'Crypto' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        FROM cryptos
        UNION ALL
        SELECT
          id, 'Index' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        FROM indexes
        UNION ALL
        SELECT
          id, 'ForeignExchange' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        FROM foreign_exchanges
        UNION ALL
        SELECT
          id, 'Commodity' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        FROM commodities
        UNION ALL
        SELECT
          id, 'InterestRate' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        FROM interest_rates
        UNION ALL
        SELECT
          id, 'Bond' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        FROM bonds
    SQL
  end
end
