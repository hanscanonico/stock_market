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
      symbol, name, category = item_fields(item)
      asset = Assets::SyncService.call(symbol: symbol, name: name, category: category)
      Rails.logger.info "✅ Successfully updated #{asset.symbol}"
      yield_result(asset: asset, symbol: asset.symbol, name: asset.name,
                   category: asset.category, success: true, error: nil)
      true
    rescue StandardError => e
      handle_failure(item, e)
      false
    end

    # #process_item rescues broadly so one asset cannot abort the batch; report every failure.
    def handle_failure(item, error)
      symbol, name, category = item_fields(item)
      Rails.logger.error "❌ Failed to update #{symbol}: #{error.message}"
      Sentry.capture_exception(error, extra: { symbol: symbol, category: category }) if Sentry.initialized?
      yield_result(asset: Asset.find_by(symbol: symbol), symbol: symbol, name: name,
                   category: category, success: false, error: error)
    end

    def yield_result(result)
      @block&.call(result)
    end

    def item_fields(item)
      return [item[:symbol], item[:name], item[:category]] if item.is_a?(Hash)

      [item.symbol, item.name, item.category]
    end
  end
end
