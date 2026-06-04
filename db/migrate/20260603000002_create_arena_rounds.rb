# frozen_string_literal: true

class CreateArenaRounds < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_rounds do |t|
      t.references :arena_agent, null: false, foreign_key: true, index: false
      t.string :horizon, null: false
      t.date :started_on, null: false
      t.date :ends_on, null: false
      t.decimal :starting_cash, precision: 18, scale: 2, null: false, default: "100000.0"
      t.decimal :cash_balance, precision: 18, scale: 2
      t.decimal :final_value, precision: 18, scale: 2
      t.decimal :return_pct, precision: 9, scale: 4
      t.decimal :fees_paid, precision: 18, scale: 2, null: false, default: "0.0"
      t.integer :trades_count, null: false, default: 0
      t.integer :rank
      t.string :status, null: false, default: "open"

      t.timestamps
    end

    add_index :arena_rounds, %i[arena_agent_id started_on]
    add_index :arena_rounds, %i[horizon status ends_on]
    add_index :arena_rounds, %i[horizon started_on return_pct]
    add_index :arena_rounds, :arena_agent_id, unique: true, where: "status = 'open'",
                                              name: "index_arena_rounds_one_open_per_agent"
  end
end
