# frozen_string_literal: true

class AddNotNullToAssetFks < ActiveRecord::Migration[8.0]
  def up
    # These columns were created without NOT NULL in M3; enforce it now.
    # The FK constraint allows NULL by design in Postgres, so this is the
    # only way to match the original polymorphic column behaviour.
    change_column_null :asset_values,   :asset_id, false
    change_column_null :holdings,       :asset_id, false
    change_column_null :watchlist_items, :asset_id, false
  end

  def down
    change_column_null :asset_values,   :asset_id, true
    change_column_null :holdings,       :asset_id, true
    change_column_null :watchlist_items, :asset_id, true
  end
end
