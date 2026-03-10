# frozen_string_literal: true

class DailyAssetUpdateJob < ApplicationJob
  queue_as :default
  sidekiq_options retry: 2

  def perform(locale = I18n.default_locale, category = nil, only_synced = false) # rubocop:disable Style/OptionalBooleanParameter
    I18n.with_locale(locale) do
      Rails.logger.info "🚀 Starting daily asset update"

      result = Assets::BulkSync.call(category: category, only_synced: only_synced) do |item_result|
        broadcast_row_result(item_result)
      end

      Rails.logger.info "✅ Daily asset update completed for #{result[:updated_count]}/#{result[:total_count]} assets"
      broadcast_completion(result[:updated_count], result[:total_count], category, only_synced)
    rescue StandardError => e
      Rails.logger.error "❌ Failed to run daily asset updates: #{e.message}"
      broadcast_failure(e, category, only_synced)
      raise
    end
  end

  private

  def broadcast_row_result(result)
    if result[:asset]&.persisted?
      Turbo::StreamsChannel.broadcast_replace_to(
        "assets",
        target: "asset_row_#{result[:symbol]}",
        partial: "admin/assets/asset_row",
        locals: { symbol_data: build_symbol_data(result[:asset]) }
      )
    else
      Turbo::StreamsChannel.broadcast_replace_to(
        "assets",
        target: "asset_row_#{result[:symbol]}",
        partial: "admin/assets/asset_row",
        locals: {
          symbol_data: {
            symbol: result[:symbol],
            name: result[:name],
            category: result[:category],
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

  def broadcast_completion(updated_count, total_count, category, only_synced)
    completion_message = if category.present?
                           I18n.t("flash.admin.sync_completed_category",
                                  category: I18n.t("categories.#{category}"),
                                  updated: updated_count,
                                  total: total_count)
                         else
                           I18n.t("flash.admin.sync_completed", updated: updated_count, total: total_count)
                         end
    Turbo::StreamsChannel.broadcast_append_to(
      "assets",
      target: "toast_container",
      partial: "shared/toast",
      locals: { message: completion_message, type: "success" }
    )

    button_target = only_synced ? "bulk_update_synced_button" : "bulk_sync_button"
    Turbo::StreamsChannel.broadcast_replace_to(
      "assets",
      target: button_target,
      partial: "admin/assets/bulk_sync_button",
      locals: { syncing: false, category: category, only_synced: only_synced }
    )
  end

  def broadcast_failure(error, category, only_synced)
    Turbo::StreamsChannel.broadcast_append_to(
      "assets",
      target: "toast_container",
      partial: "shared/toast",
      locals: { message: I18n.t("flash.admin.sync_failed", error: error.message), type: "error" }
    )

    button_target = only_synced ? "bulk_update_synced_button" : "bulk_sync_button"
    Turbo::StreamsChannel.broadcast_replace_to(
      "assets",
      target: button_target,
      partial: "admin/assets/bulk_sync_button",
      locals: { syncing: false, category: category, only_synced: only_synced }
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
