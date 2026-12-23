# frozen_string_literal: true

# The test whose settings were changed to write this one.
class AddOriginToArenaBacktests < ActiveRecord::Migration[8.0]
  def change
    add_reference :arena_backtests, :origin, foreign_key: { to_table: :arena_backtests, on_delete: :nullify }
  end
end
