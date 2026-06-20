# frozen_string_literal: true

class CreateArenaTrades < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_trades do |t|
      t.references :arena_round, null: false, foreign_key: true, index: false
      t.references :asset, null: false, foreign_key: true
      t.string :side, null: false
      t.decimal :shares, precision: 18, scale: 8, null: false
      t.decimal :price, precision: 14, scale: 4, null: false
      t.decimal :fee, precision: 18, scale: 2, null: false
      t.decimal :cash_delta, precision: 18, scale: 2, null: false
      t.date :executed_on, null: false

      t.timestamps
    end

    add_index :arena_trades, %i[arena_round_id executed_on]
  end
end
