# frozen_string_literal: true

class AddLastMatchedAssetIdsToSavedScreeners < ActiveRecord::Migration[8.1]
  def change
    add_column :saved_screeners, :last_matched_asset_ids, :bigint, array: true
  end
end
