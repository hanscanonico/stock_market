# frozen_string_literal: true

class AddLateAssetsToArenaBacktests < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_backtests, :late_assets, :jsonb, null: false, default: []
  end
end
