class CreateStockValues < ActiveRecord::Migration[8.0]
  def change
    create_table :stock_values do |t|
      t.references :stock, null: false, foreign_key: true
      t.date :date
      t.decimal :open, precision: 10, scale: 4
      t.decimal :high, precision: 10, scale: 4
      t.decimal :low, precision: 10, scale: 4
      t.decimal :close, precision: 10, scale: 4
      t.bigint :volume
      t.decimal :dividends, precision: 10, scale: 4
      t.decimal :stock_splits, precision: 10, scale: 4

      t.timestamps
    end

    add_index :stock_values, [ :stock_id, :date ], unique: true
    add_index :stock_values, :date
  end
end
