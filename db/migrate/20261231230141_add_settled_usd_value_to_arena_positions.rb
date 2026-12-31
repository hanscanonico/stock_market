# frozen_string_literal: true

class AddSettledUsdValueToArenaPositions < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_positions, :settled_usd_value, :decimal, precision: 18, scale: 2
  end
end
