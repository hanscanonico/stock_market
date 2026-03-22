# frozen_string_literal: true

class CreateWatchlistItems < ActiveRecord::Migration[8.1]
  def change
    create_table :watchlist_items do |t|
      t.references :user, null: false, foreign_key: true
      t.string :asset_type, null: false
      t.bigint :asset_id, null: false
      t.timestamps
    end

    add_index :watchlist_items, [:user_id, :asset_type, :asset_id], unique: true
    add_index :watchlist_items, [:asset_type, :asset_id]
  end
end
