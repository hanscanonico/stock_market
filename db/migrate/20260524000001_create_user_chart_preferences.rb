# frozen_string_literal: true

class CreateUserChartPreferences < ActiveRecord::Migration[8.0]
  def change
    create_table :user_chart_preferences do |t|
      t.references :user, null: false, foreign_key: true
      t.references :asset, null: true, foreign_key: true
      t.jsonb :enabled_indicators, null: false, default: []

      t.timestamps
    end

    add_index :user_chart_preferences, %i[user_id asset_id], unique: true
  end
end
