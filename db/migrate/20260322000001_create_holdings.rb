# frozen_string_literal: true

class CreateHoldings < ActiveRecord::Migration[8.0]
  def change
    create_table :holdings do |t|
      t.references :user, null: false, foreign_key: true
      t.string :asset_type, null: false
      t.bigint :asset_id, null: false
      t.decimal :shares, precision: 18, scale: 8, null: false
      t.decimal :average_price, precision: 14, scale: 4, null: false
      t.string :currency, null: false, default: "USD"

      t.timestamps
    end

    add_index :holdings, %i[asset_type asset_id]
    add_index :holdings, %i[user_id asset_type asset_id], unique: true
  end
end
