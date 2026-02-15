# frozen_string_literal: true

class AddPolymorphicColumnsToStockValues < ActiveRecord::Migration[8.0]
  def up
    # Add polymorphic columns
    add_column :stock_values, :asset_type, :string
    add_column :stock_values, :asset_id, :bigint

    # Backfill existing records - all current stock_values belong to Stock model
    execute <<-SQL
      UPDATE stock_values
      SET asset_type = 'Stock', asset_id = stock_id
      WHERE asset_type IS NULL
    SQL

    # Make columns NOT NULL after backfill
    change_column_null :stock_values, :asset_type, false
    change_column_null :stock_values, :asset_id, false

    # Add indexes
    add_index :stock_values, [:asset_type, :asset_id]
    add_index :stock_values, [:asset_type, :asset_id, :date], unique: true, name: "index_stock_values_on_asset_and_date"
  end

  def down
    remove_index :stock_values, name: "index_stock_values_on_asset_and_date"
    remove_index :stock_values, [:asset_type, :asset_id]
    remove_column :stock_values, :asset_id
    remove_column :stock_values, :asset_type
  end
end
