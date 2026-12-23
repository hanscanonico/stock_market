# frozen_string_literal: true

class CreateArenaFollows < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_follows do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :example_key, null: false
      t.string :example_symbol, null: false
      t.boolean :held, null: false, default: false
      t.date :seen_through, null: false
      t.timestamps
    end
    add_index :arena_follows, %i[user_id example_key example_symbol], unique: true
  end
end
