# frozen_string_literal: true

class AddPeakRatioToArenaPositions < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_positions, :peak_ratio, :decimal
  end
end
