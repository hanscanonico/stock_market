# frozen_string_literal: true

class RenameArenaStopLossResultsToExitLimitResults < ActiveRecord::Migration[8.1]
  def up
    remove_index :arena_stop_loss_results, name: "index_arena_stop_loss_results_on_test"
    rename_table :arena_stop_loss_results, :arena_exit_limit_results
    add_column :arena_exit_limit_results, :take_profit, :integer
    add_index :arena_exit_limit_results, %i[example_key example_symbol stop_loss trailing_stop take_profit],
              unique: true, nulls_not_distinct: true, name: "index_arena_exit_limit_results_on_test"
  end

  def down
    execute "DELETE FROM arena_exit_limit_results WHERE take_profit IS NOT NULL"
    remove_index :arena_exit_limit_results, name: "index_arena_exit_limit_results_on_test"
    remove_column :arena_exit_limit_results, :take_profit
    rename_table :arena_exit_limit_results, :arena_stop_loss_results
    add_index :arena_stop_loss_results, %i[example_key example_symbol stop_loss trailing_stop],
              unique: true, nulls_not_distinct: true, name: "index_arena_stop_loss_results_on_test"
  end
end
