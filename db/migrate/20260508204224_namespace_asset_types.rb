# frozen_string_literal: true

class NamespaceAssetTypes < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  TABLES = %w[asset_values holdings watchlist_items].freeze

  OLD_TO_NEW = {
    "Stock"          => "Assets::Stock",
    "Crypto"         => "Assets::Crypto",
    "Index"          => "Assets::Index",
    "ForeignExchange" => "Assets::ForeignExchange",
    "Commodity"      => "Assets::Commodity",
    "InterestRate"   => "Assets::InterestRate",
    "Bond"           => "Assets::Bond",
    "Etf"            => "Assets::Etf"
  }.freeze

  def up
    execute "SET SESSION default_transaction_read_only = off"

    case_sql = OLD_TO_NEW.map { |old, new_name| "WHEN '#{old}' THEN '#{new_name}'" }.join(" ")
    old_values = OLD_TO_NEW.keys.map { |v| "'#{v}'" }.join(", ")

    TABLES.each do |table|
      loop do
        result = execute <<-SQL.squish
          WITH batch AS (
            SELECT id FROM #{table}
            WHERE asset_type IN (#{old_values})
            LIMIT 50000
          )
          UPDATE #{table} SET asset_type = CASE asset_type #{case_sql} END
          FROM batch WHERE #{table}.id = batch.id
        SQL
        break if result.cmd_tuples == 0
      end
    end

    execute "DROP VIEW IF EXISTS all_assets"

    execute <<-SQL
      CREATE VIEW all_assets AS
        SELECT
          id, 'Assets::Stock' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM stocks
        UNION ALL
        SELECT
          id, 'Assets::Crypto' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM cryptos
        UNION ALL
        SELECT
          id, 'Assets::Index' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM indexes
        UNION ALL
        SELECT
          id, 'Assets::ForeignExchange' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM foreign_exchanges
        UNION ALL
        SELECT
          id, 'Assets::Commodity' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM commodities
        UNION ALL
        SELECT
          id, 'Assets::InterestRate' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM interest_rates
        UNION ALL
        SELECT
          id, 'Assets::Bond' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM bonds
        UNION ALL
        SELECT
          id, 'Assets::Etf' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM etfs
    SQL
  end

  def down
    execute "SET SESSION default_transaction_read_only = off"

    case_sql = OLD_TO_NEW.map { |old, new_name| "WHEN '#{new_name}' THEN '#{old}'" }.join(" ")
    new_values = OLD_TO_NEW.values.map { |v| "'#{v}'" }.join(", ")

    TABLES.each do |table|
      loop do
        result = execute <<-SQL.squish
          WITH batch AS (
            SELECT id FROM #{table}
            WHERE asset_type IN (#{new_values})
            LIMIT 50000
          )
          UPDATE #{table} SET asset_type = CASE asset_type #{case_sql} END
          FROM batch WHERE #{table}.id = batch.id
        SQL
        break if result.cmd_tuples == 0
      end
    end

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
        UNION ALL
        SELECT
          id, 'Etf' AS asset_type, symbol, name, custom_name, description,
          asset_values_count, last_synced_at, current_price, current_price_date,
          daily_change_percent, currency, created_at, updated_at
        FROM etfs
    SQL
  end
end
