# frozen_string_literal: true

class CreateAssetPeers < ActiveRecord::Migration[8.1]
  def change
    create_table :asset_peers do |t|
      t.references :asset, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :peer, null: false, foreign_key: { to_table: :assets, on_delete: :cascade }
      t.float :correlation, null: false
      t.date :since, null: false
      t.timestamps

      t.index %i[asset_id peer_id], unique: true
    end
  end
end
