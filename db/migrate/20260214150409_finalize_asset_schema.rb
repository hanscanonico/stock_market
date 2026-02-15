# frozen_string_literal: true

class FinalizeAssetSchema < ActiveRecord::Migration[8.0]
  def up
    # Rename stock_values table to asset_values
    rename_table :stock_values, :asset_values

    # Remove old stock_id column and its foreign key
    remove_foreign_key :asset_values, :stocks if foreign_key_exists?(:asset_values, :stocks)
    remove_index :asset_values, :stock_id if index_exists?(:asset_values, :stock_id)
    remove_column :asset_values, :stock_id

    # Remove old date index (replaced by composite polymorphic index)
    remove_index :asset_values, :date if index_exists?(:asset_values, :date)

    # Remove category column from stocks and its index
    remove_index :stocks, :category if index_exists?(:stocks, :category)
    remove_column :stocks, :category

    # Rename counter cache column in stocks
    rename_column :stocks, :stock_values_count, :asset_values_count
  end

  def down
    # Reverse the changes
    rename_column :stocks, :asset_values_count, :stock_values_count
    add_column :stocks, :category, :string
    add_index :stocks, :category

    rename_table :asset_values, :stock_values

    add_column :stock_values, :stock_id, :bigint
    add_index :stock_values, :stock_id
    add_index :stock_values, :date
    add_foreign_key :stock_values, :stocks
  end
end
