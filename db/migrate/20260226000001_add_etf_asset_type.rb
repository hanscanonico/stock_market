# frozen_string_literal: true

class AddEtfAssetType < ActiveRecord::Migration[8.0]
  def up
    create_table :etfs do |t|
      t.string :symbol, null: false
      t.string :name, null: false
      t.text :description
      t.string :custom_name
      t.integer :asset_values_count, default: 0, null: false
      t.datetime :last_synced_at
      t.decimal :current_price, precision: 10, scale: 4
      t.date :current_price_date
      t.decimal :daily_change_percent, precision: 10, scale: 2
      t.string :currency

      t.timestamps
    end

    add_index :etfs, :symbol, unique: true
    add_index :etfs, :last_synced_at
    add_index :etfs, :current_price_date
    add_index :etfs, "lower((name)::text)", name: "index_etfs_on_lower_name"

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

  def down
    execute "DROP VIEW IF EXISTS all_assets"
    drop_table :etfs
  end
end
