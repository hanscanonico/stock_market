# frozen_string_literal: true

class DailyStockUpdateJob < ApplicationJob
  queue_as :default

  def perform
    Rails.logger.info "🚀 Starting daily stock update for all stocks"

    total_count = Stock.count
    Rails.logger.info "📊 Found #{total_count} stocks to update"

    updated_count = 0
    Stock.find_each.with_index do |stock, index|
      Rails.logger.info "🔄 Updating stock #{index + 1}/#{total_count}: #{stock.symbol}"

      begin
        StockUpdateService.new(stock).call
        Rails.logger.info "✅ Successfully updated #{stock.symbol}"
        updated_count += 1
      rescue StandardError => e
        Rails.logger.error "❌ Failed to update #{stock.symbol}: #{e.message}"
        # Continue with next stock instead of failing the entire job
      end
    end

    Rails.logger.info "✅ Daily stock update completed for #{updated_count}/#{total_count} stocks"
  rescue StandardError => e
    Rails.logger.error "❌ Failed to run daily stock updates: #{e.message}"
    raise e
  end
end
