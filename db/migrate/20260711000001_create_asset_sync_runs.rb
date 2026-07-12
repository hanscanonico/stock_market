# frozen_string_literal: true

class CreateAssetSyncRuns < ActiveRecord::Migration[8.1]
  def change
    create_table :asset_sync_runs do |t|
      t.string :source, null: false, default: "schedule" # schedule | admin
      t.string :category # nil = all categories
      t.boolean :only_synced, null: false, default: false
      t.string :status, null: false, default: "running" # running | completed
      t.integer :total_count, null: false, default: 0
      t.integer :succeeded_count, null: false, default: 0
      t.integer :failed_count, null: false, default: 0
      t.datetime :finished_at

      t.timestamps
    end
    add_index :asset_sync_runs, :created_at

    create_table :asset_sync_attempts do |t|
      # Nullable: a manual single import has no parent run.
      t.references :asset_sync_run, foreign_key: true
      # Nullable: the asset may not exist yet, or be cleaned up after a failed
      # first import (see Assets::SingleSyncService).
      t.references :asset, foreign_key: true
      t.string :symbol, null: false
      t.string :category
      t.string :status, null: false # succeeded | failed
      t.integer :attempt_number, null: false, default: 1 # how many tries this outcome took
      t.date :data_through # freshness: latest data date after a successful sync
      t.string :error_class
      t.text :error_message

      t.timestamps
    end
    add_index :asset_sync_attempts, :symbol
    add_index :asset_sync_attempts, %i[asset_sync_run_id status]
    add_index :asset_sync_attempts, :created_at
  end
end
