# frozen_string_literal: true

class CreateAssetDescriptions < ActiveRecord::Migration[8.1]
  def change
    create_table :asset_descriptions do |t|
      t.references :asset, null: false, foreign_key: true, index: false
      t.string :locale, null: false
      t.text :body, null: false
      t.string :model
      t.datetime :generated_at

      t.timestamps
    end
    add_index :asset_descriptions, %i[asset_id locale], unique: true

    create_table :asset_description_batches do |t|
      t.string :anthropic_batch_id, null: false
      t.string :status
      t.integer :request_count
      t.string :custom_ids, array: true, null: false, default: []
      t.integer :succeeded_count, null: false, default: 0
      t.integer :failed_count, null: false, default: 0
      t.datetime :submitted_at
      t.datetime :imported_at

      t.timestamps
    end
    add_index :asset_description_batches, :anthropic_batch_id, unique: true
  end
end
