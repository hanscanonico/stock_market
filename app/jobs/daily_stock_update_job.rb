# frozen_string_literal: true

class DailyStockUpdateJob < ApplicationJob
  queue_as :default

  def perform
    Rails.logger.info "🚀 Starting daily stock update for all stocks"
    ActionCable.server.broadcast("sync", { event: "job_started", total_count: Stock.count })

    total_count = Stock.count
    Rails.logger.info "📊 Found #{total_count} stocks to update"

    updated_count = 0
    Stock.find_each.with_index do |stock, index|
      Rails.logger.info "🔄 Updating stock #{index + 1}/#{total_count}: #{stock.symbol}"

      begin
        StockUpdateService.new(stock).call
        stock.update_column(:last_synced_at, Time.current) # rubocop:disable Rails/SkipsModelValidations
        Rails.logger.info "✅ Successfully updated #{stock.symbol}"
        updated_count += 1

        # Broadcast individual stock update
        ActionCable.server.broadcast("sync", {
          event: "stock_updated",
          stock_id: stock.id,
          last_synced_at: stock.last_synced_at.iso8601
        })
      rescue StandardError => e
        Rails.logger.error "❌ Failed to update #{stock.symbol}: #{e.message}"
        # Continue with next stock instead of failing the entire job
      end
    end

    Rails.logger.info "✅ Daily stock update completed for #{updated_count}/#{total_count} stocks"
    ActionCable.server.broadcast("sync", {
      event: "job_completed",
      updated_count: updated_count,
      total_count: total_count
    })
  rescue StandardError => e
    Rails.logger.error "❌ Failed to run daily stock updates: #{e.message}"
    ActionCable.server.broadcast("sync", {
      event: "job_failed",
      error: e.message
    })
    raise e
  end
end
