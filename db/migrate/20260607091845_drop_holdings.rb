# frozen_string_literal: true

class DropHoldings < ActiveRecord::Migration[8.0]
  def up
    drop_table :holdings
  end

  def down
    create_table :holdings do |t|
      t.references :user, null: false, foreign_key: true
      t.references :asset, null: false, foreign_key: true
      t.decimal :shares, precision: 18, scale: 8, null: false
      t.decimal :average_price, precision: 14, scale: 4, null: false
      t.string :currency, null: false, default: "USD"

      t.timestamps
    end

    add_index :holdings, [:user_id, :asset_id], unique: true
  end
end
