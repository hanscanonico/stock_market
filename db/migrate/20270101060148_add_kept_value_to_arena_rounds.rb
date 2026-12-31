# frozen_string_literal: true

class AddKeptValueToArenaRounds < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_rounds, :kept_value, :decimal, precision: 18, scale: 2
  end
end
