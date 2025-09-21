# frozen_string_literal: true

class DailyStockUpdateJob < ApplicationJob
  queue_as :default

  def perform
    Rails.logger.info "🚀 Starting daily stock update for all stocks"

    stocks = Stock.all
    Rails.logger.info "📊 Found #{stocks.count} stocks to update"

    stocks.each_with_index do |stock, index|
      Rails.logger.info "🔄 Updating stock #{index + 1}/#{stocks.count}: #{stock.symbol}"

      begin
        StockUpdateService.new(stock).call
        Rails.logger.info "✅ Successfully updated #{stock.symbol}"
      rescue StandardError => e
        Rails.logger.error "❌ Failed to update #{stock.symbol}: #{e.message}"
        # Continue with next stock instead of failing the entire job
      end
    end

    Rails.logger.info "✅ Daily stock update completed for #{stocks.count} stocks"
  rescue StandardError => e
    Rails.logger.error "❌ Failed to run daily stock updates: #{e.message}"
    raise e
  end
end
