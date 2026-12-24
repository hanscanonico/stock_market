# frozen_string_literal: true

class CreatePriceAlerts < ActiveRecord::Migration[8.1]
  def change
    create_table :price_alerts do |t|
      t.references :user, null: false, foreign_key: true
      t.references :asset, null: false, foreign_key: true
      t.string :direction, null: false
      t.decimal :price, precision: 20, scale: 8, null: false
      t.boolean :active, null: false, default: true
      t.datetime :armed_at, null: false
      t.date :scale_on, null: false
      t.date :closes_from, null: false
      t.decimal :reached_price, precision: 20, scale: 8
      t.date :reached_on
      t.datetime :reached_at
      t.string :reached_zone
      t.datetime :notified_at
      t.timestamps
    end
  end
end
