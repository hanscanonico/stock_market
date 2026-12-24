# frozen_string_literal: true

class AddRandomDatesToArenaBacktests < ActiveRecord::Migration[8.1]
  def change
    change_table :arena_backtests, bulk: true do |t|
      t.decimal :random_beaten_pct
      t.decimal :random_low_value
      t.decimal :random_median_value
      t.decimal :random_high_value
    end
  end
end
