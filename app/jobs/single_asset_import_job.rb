# frozen_string_literal: true

class SingleAssetImportJob < ApplicationJob
  queue_as :default

  def perform(symbol, name, category, locale = I18n.default_locale) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    I18n.with_locale(locale) do # rubocop:disable Metrics/BlockLength
      Rails.logger.info "🚀 Starting import for #{symbol} (#{name})"

      asset = nil
      newly_created = false

      begin
        # Find the appropriate model class for this category
        model_class = Asset.model_class_for_category(category)

        # Find or create the asset record
        asset = model_class.find_or_initialize_by(symbol: symbol)
        newly_created = asset.new_record?
        asset.name = name
        assign_currency(asset, model_class, symbol) if newly_created
        asset.save!

        # Use AssetUpdateService to handle the import
        AssetUpdateService.new(asset).call
        asset.update_column(:last_synced_at, Time.current) # rubocop:disable Rails/SkipsModelValidations

        Rails.logger.info "✅ Successfully imported #{symbol}"

        # Build symbol_data for rendering
        symbol_data = build_symbol_data(asset, symbol, name, category)

        # Broadcast row update (this will update the entire row including the actions)
        Turbo::StreamsChannel.broadcast_replace_to(
          "assets",
          target: "asset_row_#{symbol}",
          partial: "admin/assets/asset_row",
          locals: { symbol_data: symbol_data }
        )

        # Broadcast success toast
        Turbo::StreamsChannel.broadcast_append_to(
          "assets",
          target: "toast_container",
          partial: "shared/toast",
          locals: { message: I18n.t("flash.admin.import_success", symbol: symbol), type: "success" }
        )
      rescue StandardError => e
        Rails.logger.error "❌ Failed to import #{symbol}: #{e.message}"

        # Clean up the asset record if it was newly created and import failed
        if newly_created && asset&.persisted?
          Rails.logger.info "🧹 Cleaning up newly created asset record for #{symbol}"
          asset.destroy
        end

        # Broadcast error toast
        Turbo::StreamsChannel.broadcast_append_to(
          "assets",
          target: "toast_container",
          partial: "shared/toast",
          locals: { message: I18n.t("flash.admin.import_failed", symbol: symbol, error: e.message), type: "error" }
        )

        # Reset button to sync state
        symbol_data = { symbol: symbol, name: name, category: category, synced: false }
        Turbo::StreamsChannel.broadcast_replace_to(
          "assets",
          target: "asset_row_#{symbol}_actions",
          partial: "admin/assets/asset_actions",
          locals: { symbol_data: symbol_data }
        )

        raise e
      end
    end
  end

  private

  def assign_currency(asset, model_class, symbol)
    currency_data = model_class.currency_for_symbol(symbol)
    if currency_data[:base_currency]
      asset.base_currency = currency_data[:base_currency]
      asset.quote_currency = currency_data[:quote_currency]
    else
      asset.currency = currency_data[:currency]
    end
  end

  def build_symbol_data(asset, symbol, name, category)
    {
      symbol: symbol,
      name: name,
      category: category,
      synced: true,
      last_synced_at: asset.last_synced_at,
      asset_values_count: asset.asset_values.count,
      asset_id: asset.id,
      custom_name: asset.custom_name
    }
  end
end
