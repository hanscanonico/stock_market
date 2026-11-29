# frozen_string_literal: true

class CreateConsentTallies < ActiveRecord::Migration[8.1]
  def change
    create_table :consent_tallies do |t|
      t.date :day, null: false
      t.string :choice, null: false
      t.integer :count, null: false, default: 0
      t.timestamps
    end
    add_index :consent_tallies, %i[day choice], unique: true
  end
end
