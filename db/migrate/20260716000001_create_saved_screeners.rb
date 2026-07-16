# frozen_string_literal: true

class CreateSavedScreeners < ActiveRecord::Migration[8.1]
  def change
    create_table :saved_screeners do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.string :category, null: false, default: "all"
      t.string :indicator_kind, null: false
      t.integer :period
      t.jsonb :params, null: false, default: {}
      t.string :output, null: false
      t.string :comparator, null: false
      t.decimal :threshold, precision: 20, scale: 8
      t.string :compare_kind
      t.integer :compare_period
      t.string :compare_output
      t.boolean :notify, null: false, default: true
      t.boolean :active, null: false, default: true
      t.datetime :last_run_at
      t.integer :last_match_count

      t.timestamps
    end

    # Membership snapshot: one row per (screener, asset) that currently or
    # previously matched. Rows are never deleted when an asset drops out —
    # last_matched_on drives the 7-day re-entry cooldown.
    create_table :saved_screener_matches do |t|
      t.references :saved_screener, null: false, foreign_key: true
      t.references :asset, null: false, foreign_key: true
      t.date :first_matched_on, null: false
      t.date :last_matched_on, null: false

      t.timestamps
    end
    add_index :saved_screener_matches, %i[saved_screener_id asset_id], unique: true
  end
end
