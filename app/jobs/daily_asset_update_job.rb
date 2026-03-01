# frozen_string_literal: true

class DailyAssetUpdateJob < ApplicationJob
  queue_as :default

  def perform(locale = I18n.default_locale, category = nil, only_synced = false) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    I18n.with_locale(locale) do # rubocop:disable Metrics/BlockLength
      Rails.logger.info "🚀 Starting daily asset update"

      items = collect_items(category, only_synced)
      total_count = items.size
      Rails.logger.info "📊 Found #{total_count} assets to update"

      updated_count = 0
      items.each.with_index do |item, index|
        symbol = item_symbol(item)
        Rails.logger.info "🔄 Updating asset #{index + 1}/#{total_count}: #{symbol}"

        asset = nil
        newly_created = false

        begin
          asset, newly_created = resolve_asset(item, only_synced)
          AssetUpdateService.call(asset)
          asset.update_column(:last_synced_at, Time.current) # rubocop:disable Rails/SkipsModelValidations
          Rails.logger.info "✅ Successfully updated #{symbol}"
          updated_count += 1

          broadcast_row(asset)
        rescue StandardError => e
          Rails.logger.error "❌ Failed to update #{symbol}: #{e.message}"

          # Clean up a newly created record whose first sync failed (same as SingleAssetImportJob)
          if newly_created && asset&.persisted?
            asset.destroy
            asset = nil
          end

          # Always broadcast the row so the UI reflects the final state
          broadcast_row_from_item(item, asset)
        end
      end

      Rails.logger.info "✅ Daily asset update completed for #{updated_count}/#{total_count} assets"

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
    rescue StandardError => e
      Rails.logger.error "❌ Failed to run daily asset updates: #{e.message}"

      Turbo::StreamsChannel.broadcast_append_to(
        "assets",
        target: "toast_container",
        partial: "shared/toast",
        locals: { message: I18n.t("flash.admin.sync_failed", error: e.message), type: "error" }
      )

      button_target = only_synced ? "bulk_update_synced_button" : "bulk_sync_button"
      Turbo::StreamsChannel.broadcast_replace_to(
        "assets",
        target: button_target,
        partial: "admin/assets/bulk_sync_button",
        locals: { syncing: false, category: category, only_synced: only_synced }
      )

      raise e
    end
  end

  private

  # For only_synced: AR objects already in DB with last_synced_at set.
  # For sync-all: hashes from the master symbols list (may not be in DB yet).
  def collect_items(category, only_synced)
    if only_synced
      classes = category.present? ? [Asset.model_class_for_category(category)] : Asset.asset_classes
      classes.flat_map { |klass| klass.where.not(last_synced_at: nil).to_a }
    else
      symbols = Asset.all_defined_symbols
      category.present? ? symbols.select { |s| s[:category] == category } : symbols
    end
  end

  # Returns [asset, newly_created].
  # For only_synced the item is already an AR object; for sync-all we find-or-create.
  def resolve_asset(item, only_synced)
    return [item, false] if only_synced

    model_class = Asset.model_class_for_category(item[:category])
    asset = model_class.find_or_initialize_by(symbol: item[:symbol])
    newly_created = asset.new_record?
    if newly_created
      asset.name = item[:name]
      assign_currency(asset, model_class, item[:symbol])
      asset.save!
    end
    [asset, newly_created]
  end

  def item_symbol(item)
    item.is_a?(Hash) ? item[:symbol] : item.symbol
  end

  def broadcast_row(asset)
    Turbo::StreamsChannel.broadcast_replace_to(
      "assets",
      target: "asset_row_#{asset.symbol}",
      partial: "admin/assets/asset_row",
      locals: { symbol_data: build_symbol_data_for_asset(asset) }
    )
  end

  # Broadcast after a failure: use the AR object if it still exists, otherwise fall back
  # to the original item data so the row shows its unchanged (unsynced) state.
  def broadcast_row_from_item(item, asset)
    if asset&.persisted?
      broadcast_row(asset)
    else
      sym = item_symbol(item)
      symbol_data = {
        symbol: sym,
        name:   item.is_a?(Hash) ? item[:name]     : item.name,
        category: item.is_a?(Hash) ? item[:category] : item.category,
        synced: false,
        last_synced_at: nil,
        asset_values_count: 0,
        asset_id: nil,
        custom_name: nil
      }
      Turbo::StreamsChannel.broadcast_replace_to(
        "assets",
        target: "asset_row_#{sym}",
        partial: "admin/assets/asset_row",
        locals: { symbol_data: symbol_data }
      )
    end
  end

  def assign_currency(asset, model_class, symbol)
    currency_data = model_class.currency_for_symbol(symbol)
    if currency_data[:base_currency]
      asset.base_currency = currency_data[:base_currency]
      asset.quote_currency = currency_data[:quote_currency]
    else
      asset.currency = currency_data[:currency]
    end
  end

  def build_symbol_data_for_asset(asset)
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
