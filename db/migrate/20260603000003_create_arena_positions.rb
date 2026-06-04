# frozen_string_literal: true

class CreateArenaPositions < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_positions do |t|
      t.references :arena_round, null: false, foreign_key: true, index: false
      t.references :asset, null: false, foreign_key: true
      t.decimal :shares, precision: 18, scale: 8, null: false
      t.decimal :entry_price, precision: 14, scale: 4, null: false
      t.date :entry_date, null: false
      t.decimal :exit_price, precision: 14, scale: 4
      t.date :exit_date
      t.decimal :weight, precision: 6, scale: 4
      t.string :status, null: false, default: "open"

      t.timestamps
    end

    add_index :arena_positions, %i[arena_round_id status]
  end
end
