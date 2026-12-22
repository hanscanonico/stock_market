# frozen_string_literal: true

class LetArenaExamplesTradeOneAsset < ActiveRecord::Migration[8.1]
  def change
    change_table :arena_backtests, bulk: true do |t|
      t.string :example_symbol
      t.decimal :max_drawdown_pct
      t.decimal :benchmark_max_drawdown_pct
    end
    remove_index :arena_backtests, :example_key, unique: true
    add_index :arena_backtests, %i[example_key example_symbol], unique: true, where: "example_key IS NOT NULL",
                                                                nulls_not_distinct: true
  end
end
