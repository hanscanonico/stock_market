# frozen_string_literal: true

class LetArenaBacktestsBeExamples < ActiveRecord::Migration[8.1]
  def change
    change_column_null :arena_backtests, :user_id, true
    add_column :arena_backtests, :example_key, :string
    add_index :arena_backtests, :example_key, unique: true
    add_check_constraint :arena_backtests, "user_id IS NOT NULL OR example_key IS NOT NULL",
                         name: "arena_backtests_owned_or_example"
  end
end
