# frozen_string_literal: true

class AddMonthEndValuesToArenaStockResults < ActiveRecord::Migration[8.1]
  def change
    change_table :arena_stock_results, bulk: true do |t|
      t.integer :month_end_values, :holding_month_end_values, array: true, null: false, default: []
      t.index :data_through
    end
  end
end
