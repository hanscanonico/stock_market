# frozen_string_literal: true

class BackfillAssetsFromTypedTables < ActiveRecord::Migration[8.0]
  TABLES = [
    { table: "stocks",           type: "Assets::Stock" },
    { table: "cryptos",          type: "Assets::Crypto" },
    { table: "indexes",          type: "Assets::Index" },
    { table: "foreign_exchanges", type: "Assets::ForeignExchange" },
    { table: "commodities",      type: "Assets::Commodity" },
    { table: "interest_rates",   type: "Assets::InterestRate" },
    { table: "bonds",            type: "Assets::Bond" },
    { table: "etfs",             type: "Assets::Etf" }
  ].freeze

  def up
    execute "SET LOCAL statement_timeout = 0"

    ActiveRecord::Base.transaction do
      TABLES.each do |entry|
        execute <<~SQL
          INSERT INTO assets (
            assetable_type, assetable_id,
            symbol, name, description, custom_name, currency,
            asset_values_count, last_synced_at,
            current_price, current_price_date, daily_change_percent,
            created_at, updated_at
          )
          SELECT
            '#{entry[:type]}', id,
            symbol, name, description, custom_name, currency,
            asset_values_count, last_synced_at,
            current_price, current_price_date, daily_change_percent,
            created_at, updated_at
          FROM #{entry[:table]}
        SQL
      end
    end
  end

  def down
    execute "TRUNCATE TABLE assets RESTART IDENTITY"
  end
end
