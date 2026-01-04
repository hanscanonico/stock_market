# frozen_string_literal: true

class SingleStockImportJob < ApplicationJob
  queue_as :default

  def perform(symbol, name, category) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    Rails.logger.info "🚀 Starting import for #{symbol} (#{name})"
    ActionCable.server.broadcast("sync", { event: "job_started", symbol: symbol })

    stock = nil
    newly_created = false

    begin
      # Find or create the stock record
      stock = Stock.find_or_initialize_by(symbol: symbol)
      newly_created = stock.new_record?
      stock.name = name
      stock.category = category
      stock.save!

      # Use StockUpdateService to handle the import
      StockUpdateService.new(stock).call
      stock.update_column(:last_synced_at, Time.current) # rubocop:disable Rails/SkipsModelValidations

      Rails.logger.info "✅ Successfully imported #{symbol}"

      # Broadcast success
      ActionCable.server.broadcast("sync", {
        event: "stock_updated",
        stock_id: stock.id,
        symbol: symbol,
        last_synced_at: stock.last_synced_at.iso8601,
        stock_values_count: stock.stock_values.count
      })

      ActionCable.server.broadcast("sync", {
        event: "job_completed",
        symbol: symbol,
        success: true
      })
    rescue StandardError => e
      Rails.logger.error "❌ Failed to import #{symbol}: #{e.message}"

      # Clean up the stock record if it was newly created and import failed
      if newly_created && stock&.persisted?
        Rails.logger.info "🧹 Cleaning up newly created stock record for #{symbol}"
        stock.destroy
      end

      ActionCable.server.broadcast("sync", {
        event: "job_failed",
        symbol: symbol,
        error: e.message
      })
      raise e
    end
  end
end
