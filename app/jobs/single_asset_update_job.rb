# frozen_string_literal: true

class SingleAssetUpdateJob < ApplicationJob
  queue_as :default

  def perform(symbol, name, category, locale = I18n.default_locale)
    I18n.with_locale(locale) do
      asset = Assets::SingleSyncService.call(symbol: symbol, name: name, category: category)
      broadcast_row_success(asset)
    rescue StandardError => e
      Rails.logger.error "❌ SingleAssetUpdateJob failed for #{symbol}: #{e.message}"
      broadcast_row_failure(symbol, name, category)
      raise
    end
  end

  private

  def broadcast_row_success(asset)
    Turbo::StreamsChannel.broadcast_replace_to(
      "assets",
      target: "asset_row_#{asset.symbol}",
      partial: "admin/assets/asset_row",
      locals: {
        symbol_data: {
          symbol: asset.symbol,
          name: asset.name,
          category: asset.category,
          synced: true,
          last_synced_at: asset.last_synced_at,
          asset_values_count: asset.asset_values.count,
          asset_id: asset.id,
          custom_name: asset.custom_name
        }
      }
    )
  end

  def broadcast_row_failure(symbol, name, category)
    Turbo::StreamsChannel.broadcast_replace_to(
      "assets",
      target: "asset_row_#{symbol}",
      partial: "admin/assets/asset_row",
      locals: {
        symbol_data: {
          symbol: symbol,
          name: name,
          category: category,
          synced: false,
          last_synced_at: nil,
          asset_values_count: 0,
          asset_id: nil,
          custom_name: nil
        }
      }
    )
  end
end
