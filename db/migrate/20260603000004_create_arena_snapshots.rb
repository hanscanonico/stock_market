# frozen_string_literal: true

class CreateArenaSnapshots < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_snapshots do |t|
      t.references :arena_round, null: false, foreign_key: true, index: false
      t.date :date, null: false
      t.decimal :total_value, precision: 18, scale: 2, null: false

      t.timestamps
    end

    add_index :arena_snapshots, %i[arena_round_id date], unique: true
  end
end
