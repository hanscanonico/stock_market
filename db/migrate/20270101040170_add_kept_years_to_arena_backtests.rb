# frozen_string_literal: true

class AddKeptYearsToArenaBacktests < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_backtests, :kept_until, :date
    add_reference :arena_backtests, :kept_for, foreign_key: { to_table: :arena_backtests, on_delete: :nullify }
  end
end
