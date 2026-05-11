# frozen_string_literal: true

class RecountAssetCounterCaches < ActiveRecord::Migration[8.0]
  def up
    execute "SET LOCAL statement_timeout = 0"

    execute <<~SQL
      UPDATE assets
      SET asset_values_count = (
        SELECT count(*) FROM asset_values WHERE asset_id = assets.id
      )
    SQL
  end

  def down
    # Resetting to 0 is the safest no-op reverse
    execute "UPDATE assets SET asset_values_count = 0"
  end
end
