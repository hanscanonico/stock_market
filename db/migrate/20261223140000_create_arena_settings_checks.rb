# frozen_string_literal: true

class CreateArenaSettingsChecks < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_settings_checks do |t|
      t.references :arena_backtest, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.string :status, null: false, default: "running"
      t.jsonb :runs, null: false, default: []
      t.timestamps
    end
  end
end
