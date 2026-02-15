# frozen_string_literal: true

class MigrateDataToAssetTables < ActiveRecord::Migration[8.0]
  def up
    # Since we're not in production, we'll just delete the data and start fresh
    # This is simpler than trying to migrate all the stock_values data

    # Mapping of category to table name and model name
    migrations = [
      { category: "crypto", table: "cryptos", model: "Crypto" },
      { category: "index", table: "indexes", model: "Index" },
      { category: "foreign_exchange", table: "foreign_exchanges", model: "ForeignExchange" },
      { category: "commodity", table: "commodities", model: "Commodity" },
      { category: "interest_rate", table: "interest_rates", model: "InterestRate" },
      { category: "bond", table: "bonds", model: "Bond" }
    ]

    migrations.each do |migration|
      # 1. Copy basic stock info to new table (without the values)
      execute <<-SQL
        INSERT INTO #{migration[:table]} (
          symbol, name, description, custom_name, asset_values_count,
          last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        )
        SELECT
          symbol, name, description, custom_name, 0,
          last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        FROM stocks
        WHERE category = '#{migration[:category]}'
      SQL

      # 2. Delete stock_values for this category (data will be re-imported later)
      execute <<-SQL
        DELETE FROM stock_values
        WHERE stock_id IN (
          SELECT id FROM stocks WHERE category = '#{migration[:category]}'
        )
      SQL

      # 3. Delete migrated records from stocks table
      execute <<-SQL
        DELETE FROM stocks
        WHERE category = '#{migration[:category]}'
      SQL
    end
  end

  def down
    # Reverse migration - copy data back to stocks
    migrations = [
      { category: "crypto", table: "cryptos", model: "Crypto" },
      { category: "index", table: "indexes", model: "Index" },
      { category: "foreign_exchange", table: "foreign_exchanges", model: "ForeignExchange" },
      { category: "commodity", table: "commodities", model: "Commodity" },
      { category: "interest_rate", table: "interest_rates", model: "InterestRate" },
      { category: "bond", table: "bonds", model: "Bond" }
    ]

    migrations.each do |migration|
      # 1. Copy records back to stocks
      execute <<-SQL
        INSERT INTO stocks (
          symbol, name, description, custom_name, stock_values_count, category,
          last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        )
        SELECT
          symbol, name, description, custom_name, asset_values_count, '#{migration[:category]}',
          last_synced_at, current_price, current_price_date,
          daily_change_percent, created_at, updated_at
        FROM #{migration[:table]}
      SQL

      # 2. Update stock_values to point back to stocks
      execute <<-SQL
        UPDATE stock_values
        SET asset_type = 'Stock',
            asset_id = stocks.id
        FROM stocks
        INNER JOIN #{migration[:table]} ON #{migration[:table]}.symbol = stocks.symbol
        WHERE stock_values.asset_type = '#{migration[:model]}'
          AND stock_values.asset_id = #{migration[:table]}.id
      SQL

      # 3. Truncate the asset table
      execute "TRUNCATE TABLE #{migration[:table]}"
    end

    # Re-add foreign key constraint
    add_foreign_key :stock_values, :stocks unless foreign_key_exists?(:stock_values, :stocks)
  end
end
