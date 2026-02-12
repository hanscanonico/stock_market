class AddMissingIndexesToStocks < ActiveRecord::Migration[8.0]
  def change
    # Index for category filtering
    add_index :stocks, :category

    # Functional index for case-insensitive name search
    add_index :stocks, "LOWER(name)", name: "index_stocks_on_lower_name"
  end
end
