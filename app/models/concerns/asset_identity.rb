# frozen_string_literal: true

module AssetIdentity
  def asset_record_id(asset)
    asset.is_a?(Asset) ? asset.id : asset.asset&.id
  end
end
