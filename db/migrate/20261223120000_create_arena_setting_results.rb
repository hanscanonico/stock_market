# frozen_string_literal: true

class CreateArenaSettingResults < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_setting_results do |t|
      t.string :example_key, null: false
      t.string :example_symbol, null: false
      t.string :indicator
      t.string :field
      t.integer :value
      t.integer :step
      t.date :starts_on, null: false
      t.date :data_through, null: false
      t.decimal :final_value, null: false
      t.datetime :created_at, null: false
      t.index %i[example_key example_symbol indicator field value step], unique: true, nulls_not_distinct: true,
                                                                         name: "index_arena_setting_results_on_test"
    end
  end
end
