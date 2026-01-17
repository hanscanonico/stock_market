# frozen_string_literal: true

module Admin
  class StocksController < Admin::BaseController
    before_action :set_stock, only: [:edit, :update]

    def index # rubocop:disable Metrics/AbcSize
      # Get all defined symbols from constants
      all_defined_symbols = Stock.all_defined_symbols

      # Load all stocks from database
      stocks_in_db = Stock.all.index_by(&:symbol)

      # Build view objects combining constants and database data
      symbols = all_defined_symbols.map do |symbol_data|
        stock = stocks_in_db[symbol_data[:symbol]]

        {
          symbol: symbol_data[:symbol],
          name: symbol_data[:name],
          category: symbol_data[:category],
          synced: stock.present?,
          last_synced_at: stock&.last_synced_at,
          stock_values_count: stock&.stock_values_count || 0,
          stock_id: stock&.id,
          custom_name: stock&.custom_name
        }
      end

      # Apply category filter if present
      if params[:category].present? && params[:category] != "all"
        symbols = symbols.select { |s| s[:category] == params[:category] }
      end

      # Pagination with pagy_array
      @pagy, @symbols = pagy_array(symbols)

      # For the category filter dropdown
      @categories = Stock.categories.keys
      @selected_category = params[:category] || "all"
    end

    def edit; end

    def update
      if @stock.update(stock_params)
        redirect_to admin_stocks_path, notice: "Stock custom name updated successfully." # rubocop:disable Rails/I18nLocaleTexts
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def sync
      DailyStockUpdateJob.perform_later

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.replace(
              "bulk_sync_button",
              partial: "admin/stocks/bulk_sync_button",
              locals: { syncing: true }
            ),
            turbo_stream.append(
              "toast_container",
              partial: "shared/toast",
              locals: { message: "Bulk sync started! Updating all stocks...", type: "info" }
            )
          ]
        end
        format.json { render json: { status: "queued", message: "Stock sync job has been queued" } }
      end
    end

    def sync_single
      symbol = params[:symbol]
      name = params[:name]
      category = params[:category]

      unless symbol && name && category
        respond_to do |format|
          format.turbo_stream { head :bad_request }
          format.json { render json: { status: "error", message: "Missing required parameters" }, status: :bad_request }
        end
        return
      end

      SingleStockImportJob.perform_later(symbol, name, category)

      # Respond with loading state and toast
      symbol_data = { symbol: symbol, name: name, category: category, synced: false, loading: true }
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.replace(
              "stock_row_#{symbol}_actions",
              partial: "admin/stocks/stock_actions",
              locals: { symbol_data: symbol_data }
            ),
            turbo_stream.append(
              "toast_container",
              partial: "shared/toast",
              locals: { message: "Syncing #{symbol}...", type: "info" }
            )
          ]
        end
        format.json { render json: { status: "queued", message: "Import job queued for #{symbol}" } }
      end
    end

    private

    def set_stock
      @stock = Stock.find(params[:id])
    end

    def stock_params
      params.expect(stock: [:custom_name])
    end
  end
end
