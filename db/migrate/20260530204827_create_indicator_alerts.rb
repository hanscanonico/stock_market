# frozen_string_literal: true

class CreateIndicatorAlerts < ActiveRecord::Migration[8.1]
  def change
    create_table :indicator_alerts do |t|
      t.references :user, null: false, foreign_key: true
      t.references :asset, null: false, foreign_key: true

      # Left series
      t.string :indicator_kind, null: false
      t.integer :period
      t.jsonb :params, default: {}
      t.string :output, null: false

      # Comparator
      t.string :comparator, null: false

      # Right side — threshold branch (mutually exclusive with compare_* branch)
      t.decimal :threshold, precision: 20, scale: 8

      # Right side — series comparison branch
      t.string :compare_kind
      t.integer :compare_period
      t.string :compare_output

      # State
      t.boolean :active, default: true, null: false
      t.boolean :repeat, default: true, null: false
      t.datetime :last_triggered_at
      t.decimal :last_value, precision: 20, scale: 8
      t.integer :cooldown_hours, default: 24, null: false

      t.timestamps
    end

    add_index :indicator_alerts, %i[user_id active]
    add_index :indicator_alerts, %i[asset_id active]
  end
end
