# frozen_string_literal: true

class CreateArenaStopLossResults < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_stop_loss_results do |t|
      t.string :example_key, null: false
      t.string :example_symbol, null: false
      t.integer :stop_loss
      t.date :starts_on, null: false
      t.date :data_through, null: false
      t.decimal :final_value, null: false
      t.decimal :max_drawdown_pct, null: false
      t.datetime :created_at, null: false

      t.index %i[example_key example_symbol stop_loss], unique: true, nulls_not_distinct: true,
                                                        name: "index_arena_stop_loss_results_on_test"
    end
  end
end
