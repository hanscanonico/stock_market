# frozen_string_literal: true

class WidenArenaRoundsReturnPct < ActiveRecord::Migration[8.1]
  def up   = change_column :arena_rounds, :return_pct, :decimal, precision: 12, scale: 4
  def down = change_column :arena_rounds, :return_pct, :decimal, precision: 9, scale: 4
end
