# frozen_string_literal: true

class AddFixedMixesToArena < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_rounds, :rebalanced_on, :date
    add_column :arena_positions, :restated_from, :decimal
    add_column :arena_backtests, :untouched, :jsonb, null: false, default: []
  end
end
