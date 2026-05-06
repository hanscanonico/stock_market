# frozen_string_literal: true

module Assets
  class SingleSyncService
    include Callable

    def initialize(symbol:, name:, category:)
      @symbol = symbol
      @name = name
      @category = category
    end

    def call
      Rails.logger.info "🚀 Starting import for #{@symbol} (#{@name})"

      asset = nil
      newly_created = false

      result = Assets::AssetResolverService.call(symbol: @symbol, name: @name, category: @category)
      asset = result[:asset]
      newly_created = result[:newly_created]

      Assets::UpdateService.call(asset)
      asset.update_column(:last_synced_at, Time.current) # rubocop:disable Rails/SkipsModelValidations
      Rails.logger.info "✅ Successfully imported #{@symbol}"

      asset
    rescue StandardError => e
      Rails.logger.error "❌ Failed to import #{@symbol}: #{e.message}"

      if newly_created && asset&.persisted?
        Rails.logger.info "🧹 Cleaning up newly created asset record for #{@symbol}"
        asset.destroy
      end

      raise
    end
  end
end
