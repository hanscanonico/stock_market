# frozen_string_literal: true

class DailyAssetUpdateJob < ApplicationJob
  queue_as :default

  def perform(locale = I18n.default_locale) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    I18n.with_locale(locale) do # rubocop:disable Metrics/BlockLength
      Rails.logger.info "🚀 Starting daily asset update for all assets"

      total_count = count_all_assets
      Rails.logger.info "📊 Found #{total_count} assets to update"

      updated_count = 0
      Asset.asset_classes.each do |klass|
        klass.find_each.with_index do |asset, _index|
          Rails.logger.info "🔄 Updating asset #{updated_count + 1}/#{total_count}: #{asset.symbol} (#{asset.class.name})" # rubocop:disable Layout/LineLength

          begin
            AssetUpdateService.new(asset).call
            asset.update_column(:last_synced_at, Time.current) # rubocop:disable Rails/SkipsModelValidations
            Rails.logger.info "✅ Successfully updated #{asset.symbol}"
            updated_count += 1

            # Broadcast row update
            symbol_data = build_symbol_data_for_asset(asset)
            Turbo::StreamsChannel.broadcast_replace_to(
              "assets",
              target: "asset_row_#{asset.symbol}",
              partial: "admin/assets/asset_row",
              locals: { symbol_data: symbol_data }
            )
          rescue StandardError => e
            Rails.logger.error "❌ Failed to update #{asset.symbol}: #{e.message}"
            # Continue with next asset instead of failing the entire job
          end
        end
      end

      Rails.logger.info "✅ Daily asset update completed for #{updated_count}/#{total_count} assets"

      # Broadcast completion toast
      Turbo::StreamsChannel.broadcast_append_to(
        "assets",
        target: "toast_container",
        partial: "shared/toast",
        locals: {
          message: I18n.t("flash.admin.sync_completed", updated: updated_count, total: total_count),
          type: "success"
        }
      )

      # Broadcast bulk sync button reset
      Turbo::StreamsChannel.broadcast_replace_to(
        "assets",
        target: "bulk_sync_button",
        partial: "admin/assets/bulk_sync_button",
        locals: { syncing: false }
      )
    rescue StandardError => e
      Rails.logger.error "❌ Failed to run daily asset updates: #{e.message}"

      # Broadcast error toast
      Turbo::StreamsChannel.broadcast_append_to(
        "assets",
        target: "toast_container",
        partial: "shared/toast",
        locals: { message: I18n.t("flash.admin.sync_failed", error: e.message), type: "error" }
      )

      # Reset button
      Turbo::StreamsChannel.broadcast_replace_to(
        "assets",
        target: "bulk_sync_button",
        partial: "admin/assets/bulk_sync_button",
        locals: { syncing: false }
      )

      raise e
    end
  end

  private

  def count_all_assets
    Asset.asset_classes.sum(&:count)
  end

  def build_symbol_data_for_asset(asset)
    {
      symbol: asset.symbol,
      name: asset.name,
      category: asset.category,
      synced: true,
      last_synced_at: asset.last_synced_at,
      asset_values_count: asset.asset_values_count,
      asset_id: asset.id,
      custom_name: asset.custom_name
    }
  end
end
