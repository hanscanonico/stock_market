# frozen_string_literal: true

class AddPriceSourceToAssetSyncAttempts < ActiveRecord::Migration[8.1]
  def change
    add_column :asset_sync_attempts, :price_source, :string
  end
end
