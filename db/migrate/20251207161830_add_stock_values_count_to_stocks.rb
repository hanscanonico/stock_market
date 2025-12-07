# frozen_string_literal: true

class AddStockValuesCountToStocks < ActiveRecord::Migration[8.0]
  def change
    add_column :stocks, :stock_values_count, :integer, default: 0, null: false

    reversible do |dir|
      dir.up do
        Stock.find_each do |stock|
          Stock.reset_counters(stock.id, :stock_values)
        end
      end
    end
  end
end
