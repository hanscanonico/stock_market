# frozen_string_literal: true

class AddNameToArenaBacktests < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_backtests, :name, :string
  end
end
