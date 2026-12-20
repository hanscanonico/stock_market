# frozen_string_literal: true

module Admin
  # The symbol_data the admin/assets/asset_row partial renders; asset is nil for a symbol never synced.
  module AssetRow
    def self.symbol_data(symbol:, name:, category:, asset:)
      {
        symbol: symbol,
        name: name,
        category: category,
        synced: asset.present?,
        last_synced_at: asset&.last_synced_at,
        asset_values_count: asset&.asset_values_count || 0,
        asset_id: asset&.id,
        custom_name: asset&.custom_name
      }
    end
  end
end
