# frozen_string_literal: true

class SingleAssetUpdateJob < ApplicationJob
  include AssetSyncJob

  queue_as :imports

  def perform(symbol, name, category, locale = I18n.default_locale, run_id: nil, full_history: false)
    I18n.with_locale(locale) do
      asset = Assets::SyncService.call(symbol: symbol, name: name, category: category,
                                       history: full_history ? :full : :reread)
      broadcast_row_success(asset)
      record_sync_success(asset, run_id: run_id)
    rescue StandardError => e
      Rails.logger.error "❌ SingleAssetUpdateJob failed for #{symbol} (attempt #{executions}): #{e.message}"
      # Let a retryable transient bubble up silently so retry_on reschedules it;
      # only surface the failure to the operator once retries are exhausted.
      raise unless final_import_attempt?(e)

      report_final_failure(symbol, category, e)
      broadcast_row_failure(symbol, name, category, e)
      record_sync_failure(symbol, category, e, run_id: run_id)
      raise unless no_data?(e)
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

  def broadcast_row_failure(symbol, name, category, error)
    existing = Asset.find_by_symbol(symbol)

    symbol_data = if existing
                    {
                      symbol: existing.symbol,
                      name: existing.custom_name.presence || existing.name,
                      category: existing.category,
                      synced: true,
                      last_synced_at: existing.last_synced_at,
                      asset_values_count: existing.asset_values_count,
                      asset_id: existing.id,
                      custom_name: existing.custom_name
                    }
                  else
                    { symbol: symbol, name: name, category: category, synced: false,
                      last_synced_at: nil, asset_values_count: 0, asset_id: nil, custom_name: nil }
                  end

    Turbo::StreamsChannel.broadcast_replace_to(
      "assets",
      target: "asset_row_#{symbol}",
      partial: "admin/assets/asset_row",
      locals: { symbol_data: symbol_data }
    )

    Turbo::StreamsChannel.broadcast_append_to(
      "assets",
      target: "toast_container",
      partial: "shared/toast",
      locals: { message: I18n.t("flash.admin.import_failed", symbol: symbol, error: error.message), type: "error" }
    )
  end
end
