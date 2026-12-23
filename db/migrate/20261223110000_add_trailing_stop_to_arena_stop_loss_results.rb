# frozen_string_literal: true

class AddTrailingStopToArenaStopLossResults < ActiveRecord::Migration[8.1]
  NAME = "index_arena_stop_loss_results_on_test"

  def up
    add_column :arena_stop_loss_results, :trailing_stop, :integer
    remove_index :arena_stop_loss_results, name: NAME
    add_index :arena_stop_loss_results, %i[example_key example_symbol stop_loss trailing_stop],
              unique: true, nulls_not_distinct: true, name: NAME
  end

  def down
    execute "DELETE FROM arena_stop_loss_results WHERE trailing_stop IS NOT NULL"
    remove_index :arena_stop_loss_results, name: NAME
    remove_column :arena_stop_loss_results, :trailing_stop
    add_index :arena_stop_loss_results, %i[example_key example_symbol stop_loss],
              unique: true, nulls_not_distinct: true, name: NAME
  end
end
