# frozen_string_literal: true

class CreateArenaStockResults < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_stock_results do |t|
      t.string :example_key, null: false
      t.string :example_symbol, null: false
      t.date :starts_on, null: false
      t.date :data_through, null: false
      t.decimal :final_value, null: false
      t.decimal :max_drawdown_pct, null: false
      t.decimal :days_invested_pct, null: false
      t.integer :closed_trades_count, null: false
      t.integer :winning_trades_count, null: false
      t.decimal :holding_value, null: false
      t.decimal :holding_max_drawdown_pct, null: false
      t.datetime :created_at, null: false
      t.index %i[example_symbol example_key], unique: true
    end
  end
end
