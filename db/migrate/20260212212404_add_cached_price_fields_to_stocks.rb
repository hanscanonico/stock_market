class AddCachedPriceFieldsToStocks < ActiveRecord::Migration[8.0]
  def change
    add_column :stocks, :current_price, :decimal, precision: 10, scale: 4
    add_column :stocks, :current_price_date, :date
    add_column :stocks, :daily_change_percent, :decimal, precision: 10, scale: 2

    add_index :stocks, :current_price_date
  end
end
