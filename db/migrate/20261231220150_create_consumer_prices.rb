# frozen_string_literal: true

class CreateConsumerPrices < ActiveRecord::Migration[8.1]
  def change
    create_table :consumer_prices do |t|
      t.string :series_id, null: false
      t.date :month, null: false
      t.decimal :level, precision: 10, scale: 3, null: false
      t.timestamps

      t.index %i[series_id month], unique: true
    end
  end
end
