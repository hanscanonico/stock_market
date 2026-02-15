# frozen_string_literal: true

class AssetCacheUpdater
  def self.call(asset)
    new(asset).call
  end

  def initialize(asset)
    @asset = asset
  end

  def call
    latest_value = @asset.asset_values.order(date: :desc).first

    if latest_value
      @asset.update_columns(
        current_price: latest_value.close,
        current_price_date: latest_value.date,
        daily_change_percent: latest_value.daily_return
      )
    else
      @asset.update_columns(
        current_price: nil,
        current_price_date: nil,
        daily_change_percent: nil
      )
    end
  end
end
