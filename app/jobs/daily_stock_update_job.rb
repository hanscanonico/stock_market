# frozen_string_literal: true

class DailyStockUpdateJob < ApplicationJob
  queue_as :default

  def perform # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    Rails.logger.info "🚀 Starting daily stock update for all stocks"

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

        # Broadcast row update
        symbol_data = build_symbol_data_for_stock(stock)
        Turbo::StreamsChannel.broadcast_replace_to(
          "stocks",
          target: "stock_row_#{stock.symbol}",
          partial: "admin/stocks/stock_row",
          locals: { symbol_data: symbol_data }
        )
      rescue StandardError => e
        Rails.logger.error "❌ Failed to update #{stock.symbol}: #{e.message}"
        # Continue with next stock instead of failing the entire job
      end
    end

    Rails.logger.info "✅ Daily stock update completed for #{updated_count}/#{total_count} stocks"

    # Broadcast completion toast
    Turbo::StreamsChannel.broadcast_append_to(
      "stocks",
      target: "toast_container",
      partial: "shared/toast",
      locals: {
        message: "Stock sync completed! Updated #{updated_count} of #{total_count} stocks.",
        type: "success"
      }
    )

    # Broadcast bulk sync button reset
    Turbo::StreamsChannel.broadcast_replace_to(
      "stocks",
      target: "bulk_sync_button",
      partial: "admin/stocks/bulk_sync_button",
      locals: { syncing: false }
    )
  rescue StandardError => e
    Rails.logger.error "❌ Failed to run daily stock updates: #{e.message}"

    # Broadcast error toast
    Turbo::StreamsChannel.broadcast_append_to(
      "stocks",
      target: "toast_container",
      partial: "shared/toast",
      locals: { message: "Sync failed: #{e.message}", type: "error" }
    )

    # Reset button
    Turbo::StreamsChannel.broadcast_replace_to(
      "stocks",
      target: "bulk_sync_button",
      partial: "admin/stocks/bulk_sync_button",
      locals: { syncing: false }
    )

    raise e
  end

  private

  def build_symbol_data_for_stock(stock)
    {
      symbol: stock.symbol,
      name: stock.name,
      category: stock.category,
      synced: true,
      last_synced_at: stock.last_synced_at,
      stock_values_count: stock.stock_values_count,
      stock_id: stock.id,
      custom_name: stock.custom_name
    }
  end
end
