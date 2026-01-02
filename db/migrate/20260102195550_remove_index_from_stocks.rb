class RemoveIndexFromStocks < ActiveRecord::Migration[8.0]
  def change
    remove_column :stocks, :index, :string
  end
end
