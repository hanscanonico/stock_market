# frozen_string_literal: true

class AddRestingAssetsToArenaRounds < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_rounds, :resting_asset_ids, :bigint, array: true, null: false, default: []
  end
end
