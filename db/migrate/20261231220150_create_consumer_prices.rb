# frozen_string_literal: true

class CreateConsumerPrices < ActiveRecord::Migration[8.1]
  def change
    create_table :consumer_prices do |t|
      t.string :series_id, null: false
      t.date :month, null: false
      # Null for a month the office never published, as October 2025.
      t.decimal :level, precision: 10, scale: 3
      t.timestamps

      t.index %i[series_id month], unique: true
    end
  end
end
