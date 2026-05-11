# frozen_string_literal: true

class RewirePolymorphicFksToAssets < ActiveRecord::Migration[8.0]
  TABLES = %w[asset_values holdings watchlist_items].freeze

  def up
    execute "SET LOCAL statement_timeout = 0"

    # Add new asset_id column to each table
    TABLES.each do |table|
      add_column table, :new_asset_id, :bigint
      add_index table, :new_asset_id, name: "index_#{table}_on_new_asset_id"
    end

    # Populate new_asset_id via join with assets table
    TABLES.each do |table|
      execute <<~SQL
        UPDATE #{table}
        SET new_asset_id = a.id
        FROM assets a
        WHERE a.assetable_type = #{table}.asset_type
          AND a.assetable_id   = #{table}.asset_id
      SQL

      # Delete orphaned rows (pointing to assetables deleted in M0 cleanup)
      orphan_count = execute("SELECT count(*) FROM #{table} WHERE new_asset_id IS NULL").first["count"].to_i
      if orphan_count > 0
        say "Deleting #{orphan_count} orphaned rows from #{table} (assetable no longer exists)"
        execute "DELETE FROM #{table} WHERE new_asset_id IS NULL"
      end
    end

    # Drop old polymorphic columns and indexes, rename new column
    TABLES.each do |table|
      remove_index table, name: "index_#{table}_on_new_asset_id"

      case table
      when "asset_values"
        remove_index table, name: "index_asset_values_on_asset_type_and_asset_id" if index_exists?(table, %i[asset_type asset_id])
        remove_index table, name: "index_asset_values_on_asset_and_date" if index_exists?(table, %i[asset_type asset_id date])
        remove_columns table, :asset_type, :asset_id
        rename_column table, :new_asset_id, :asset_id
        add_index table, %i[asset_id date], unique: true, name: "index_asset_values_on_asset_id_and_date"
        add_index table, :asset_id, name: "index_asset_values_on_asset_id"
        add_foreign_key table, :assets, column: :asset_id

      when "holdings"
        remove_index table, name: "index_holdings_on_user_id_and_asset_type_and_asset_id" if index_exists?(table, %i[user_id asset_type asset_id])
        remove_columns table, :asset_type, :asset_id
        rename_column table, :new_asset_id, :asset_id
        add_index table, %i[user_id asset_id], unique: true, name: "index_holdings_on_user_id_and_asset_id"
        add_index table, :asset_id, name: "index_holdings_on_asset_id"
        add_foreign_key table, :assets, column: :asset_id

      when "watchlist_items"
        remove_index table, name: "index_watchlist_items_on_user_id_and_asset_type_and_asset_id" if index_exists?(table, %i[user_id asset_type asset_id])
        remove_columns table, :asset_type, :asset_id
        rename_column table, :new_asset_id, :asset_id
        add_index table, %i[user_id asset_id], unique: true, name: "index_watchlist_items_on_user_id_and_asset_id"
        add_index table, :asset_id, name: "index_watchlist_items_on_asset_id"
        add_foreign_key table, :assets, column: :asset_id
      end
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
