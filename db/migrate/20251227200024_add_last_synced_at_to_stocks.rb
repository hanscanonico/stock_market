# frozen_string_literal: true

class AddLastSyncedAtToStocks < ActiveRecord::Migration[8.0]
  def change
    add_column :stocks, :last_synced_at, :datetime
    add_index :stocks, :last_synced_at
  end
end
