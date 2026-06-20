# frozen_string_literal: true

module Assets
  class BulkSyncService
    include Callable

    def initialize(category:, only_synced:, &block)
      @category = category
      @only_synced = only_synced
      @block = block
    end

    def call
      items = collect_items
      total_count = items.size
      updated_count = 0

      Rails.logger.info "📊 Found #{total_count} assets to update"

      items.each.with_index do |item, index|
        sym = item.is_a?(Hash) ? item[:symbol] : item.symbol
        Rails.logger.info "🔄 Updating asset #{index + 1}/#{total_count}: #{sym}"
        updated_count += 1 if process_item(item)
      end

      { updated_count: updated_count, total_count: total_count }
    end

    private

    def collect_items
      if @only_synced
        scope = Asset.where.not(last_synced_at: nil)
        scope = scope.by_type(@category) if @category.present?
        scope.to_a
      else
        symbols = Asset.all_defined_symbols
        @category.present? ? symbols.select { |s| s[:category] == @category } : symbols
      end
    end

    def process_item(item)
      newly_created = false
      asset = nil

      asset, newly_created = resolve_asset(item)
      Assets::UpdateService.call(asset)
      asset.update_column(:last_synced_at, Time.current) # rubocop:disable Rails/SkipsModelValidations
      Rails.logger.info "✅ Successfully updated #{asset.symbol}"
      yield_result(asset: asset, symbol: asset.symbol, name: asset.name,
                   category: asset.category, success: true, error: nil)
      true
    rescue StandardError => e
      handle_failure(item, asset, newly_created, e)
      false
    end

    # A single asset's failure must not abort the whole batch, so the rescue in
    # #process_item stays broad — but every failure is reported to Sentry here
    # instead of being swallowed into the log only.
    def handle_failure(item, asset, newly_created, error)
      sym, name_val, category_val = item_fields(item)
      Rails.logger.error "❌ Failed to update #{sym}: #{error.message}"
      Sentry.capture_exception(error, extra: { symbol: sym, category: category_val }) if Sentry.initialized?
      asset = cleanup_new_asset(asset, newly_created)
      yield_result(asset: asset, symbol: sym, name: name_val,
                   category: category_val, success: false, error: error)
    end

    def yield_result(result)
      @block&.call(result)
    end

    def cleanup_new_asset(asset, newly_created)
      return asset unless newly_created && asset&.persisted?

      asset.destroy
      nil
    end

    def item_fields(item)
      return [item[:symbol], item[:name], item[:category]] if item.is_a?(Hash)

      [item.symbol, item.name, item.category]
    end

    def resolve_asset(item)
      return [item, false] if @only_synced

      result = Assets::AssetResolverService.call(
        symbol: item[:symbol],
        name: item[:name],
        category: item[:category]
      )
      [result[:asset], result[:newly_created]]
    end
  end
end
