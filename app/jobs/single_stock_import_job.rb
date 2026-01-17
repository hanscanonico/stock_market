# frozen_string_literal: true

class SingleStockImportJob < ApplicationJob
  queue_as :default

  def perform(symbol, name, category) # rubocop:disable Metrics/MethodLength
    Rails.logger.info "🚀 Starting import for #{symbol} (#{name})"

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

      # Build symbol_data for rendering
      symbol_data = build_symbol_data(stock, symbol, name, category)

      # Broadcast row update (this will update the entire row including the actions)
      Turbo::StreamsChannel.broadcast_replace_to(
        "stocks",
        target: "stock_row_#{symbol}",
        partial: "admin/stocks/stock_row",
        locals: { symbol_data: symbol_data }
      )

      # Broadcast success toast
      Turbo::StreamsChannel.broadcast_append_to(
        "stocks",
        target: "toast_container",
        partial: "shared/toast",
        locals: { message: "Successfully imported #{symbol}!", type: "success" }
      )
    rescue StandardError => e
      Rails.logger.error "❌ Failed to import #{symbol}: #{e.message}"

      # Clean up the stock record if it was newly created and import failed
      if newly_created && stock&.persisted?
        Rails.logger.info "🧹 Cleaning up newly created stock record for #{symbol}"
        stock.destroy
      end

      # Broadcast error toast
      Turbo::StreamsChannel.broadcast_append_to(
        "stocks",
        target: "toast_container",
        partial: "shared/toast",
        locals: { message: "Failed to import #{symbol}: #{e.message}", type: "error" }
      )

      # Reset button to sync state
      symbol_data = { symbol: symbol, name: name, category: category, synced: false }
      Turbo::StreamsChannel.broadcast_replace_to(
        "stocks",
        target: "stock_row_#{symbol}_actions",
        partial: "admin/stocks/stock_actions",
        locals: { symbol_data: symbol_data }
      )

      raise e
    end
  end

  private

  def build_symbol_data(stock, symbol, name, category)
    {
      symbol: symbol,
      name: name,
      category: category,
      synced: true,
      last_synced_at: stock.last_synced_at,
      stock_values_count: stock.stock_values.count,
      stock_id: stock.id,
      custom_name: stock.custom_name
    }
  end
end
