# frozen_string_literal: true

class CreateArenaMonkeyBands < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_monkey_bands do |t|
      t.string :horizon, null: false
      t.date :started_on, null: false
      t.date :ends_on, null: false
      t.jsonb :lines, null: false, default: {}
      t.date :closed_on
      t.timestamps
    end
    add_index :arena_monkey_bands, %i[horizon started_on ends_on], unique: true

    add_column :arena_rounds, :monkeys_beaten, :integer
    add_check_constraint :arena_rounds, "monkeys_beaten BETWEEN 0 AND 1000", name: "arena_rounds_monkeys_beaten_range"
  end
end
