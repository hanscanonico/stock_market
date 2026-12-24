# frozen_string_literal: true

class AddDayRangeToPriceAlerts < ActiveRecord::Migration[8.1]
  def up
    change_table :price_alerts, bulk: true do |t|
      t.date :range_from
      t.decimal :price_at_check, precision: 20, scale: 8
    end
    execute "UPDATE price_alerts SET range_from = GREATEST(closes_from, CURRENT_DATE) + 1"
    change_column_null :price_alerts, :range_from, false
  end

  def down
    change_table :price_alerts, bulk: true do |t|
      t.remove :range_from, :price_at_check
    end
  end
end
