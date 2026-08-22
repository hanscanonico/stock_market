# frozen_string_literal: true

class SingleAssetImportJob < ApplicationJob
  include AssetSyncJob

  queue_as :imports

  def perform(symbol, name, category, locale = I18n.default_locale)
    I18n.with_locale(locale) do
      asset = Assets::SingleSyncService.call(symbol: symbol, name: name, category: category)
      broadcast_success(asset)
      record_sync_success(asset)
      emit_data_updated_event(asset)
    rescue StandardError => e
      # Retryable transients bubble up silently for retry_on; surface to the
      # operator only once retries are exhausted.
      raise unless final_import_attempt?(e)

      report_final_failure(symbol, category, e)
      broadcast_failure(symbol, name, category, e)
      record_sync_failure(symbol, category, e)
      raise
    end
  end

  private

  def broadcast_success(asset)
    Turbo::StreamsChannel.broadcast_replace_to(
      "assets",
      target: "asset_row_#{asset.symbol}",
      partial: "admin/assets/asset_row",
      locals: { symbol_data: build_symbol_data(asset) }
    )
    Turbo::StreamsChannel.broadcast_append_to(
      "assets",
      target: "toast_container",
      partial: "shared/toast",
      locals: { message: I18n.t("flash.admin.import_success", symbol: asset.symbol), type: "success" }
    )
  end

  def broadcast_failure(symbol, name, category, error)
    Turbo::StreamsChannel.broadcast_append_to(
      "assets",
      target: "toast_container",
      partial: "shared/toast",
      locals: { message: I18n.t("flash.admin.import_failed", symbol: symbol, error: error.message), type: "error" }
    )
    Turbo::StreamsChannel.broadcast_replace_to(
      "assets",
      target: "asset_row_#{symbol}_actions",
      partial: "admin/assets/asset_actions",
      locals: { symbol_data: { symbol: symbol, name: name, category: category, synced: false } }
    )
  end

  def build_symbol_data(asset)
    {
      symbol: asset.symbol,
      name: asset.name,
      category: asset.category,
      synced: true,
      last_synced_at: asset.last_synced_at,
      asset_values_count: asset.asset_values.count,
      asset_id: asset.id,
      custom_name: asset.custom_name
    }
  end
end
