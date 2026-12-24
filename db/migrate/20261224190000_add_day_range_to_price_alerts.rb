# frozen_string_literal: true

class AddDayRangeToPriceAlerts < ActiveRecord::Migration[8.1]
  def change
    change_table :price_alerts, bulk: true do |t|
      t.date :range_short_on
      t.decimal :price_at_check, precision: 20, scale: 8
    end
  end
end
