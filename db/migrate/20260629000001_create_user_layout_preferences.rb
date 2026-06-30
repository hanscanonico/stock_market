# frozen_string_literal: true

class CreateUserLayoutPreferences < ActiveRecord::Migration[8.0]
  def change
    create_table :user_layout_preferences do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :block_order, array: true, null: false, default: []

      t.timestamps
    end
  end
end
