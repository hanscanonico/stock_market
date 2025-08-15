class CreateStocks < ActiveRecord::Migration[8.0]
  def change
    create_table :stocks do |t|
      t.string :symbol
      t.string :name
      t.string :index
      t.text :description

      t.timestamps
    end

    add_index :stocks, :symbol, unique: true
  end
end
