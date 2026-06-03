# frozen_string_literal: true

class CreateScreenerUsages < ActiveRecord::Migration[8.1]
  def change
    create_table :screener_usages do |t|
      t.references :user, null: false, foreign_key: true
      t.date :scan_date, null: false
      t.string :fingerprint, null: false

      t.timestamps
    end

    add_index :screener_usages, %i[user_id scan_date fingerprint], unique: true
  end
end
