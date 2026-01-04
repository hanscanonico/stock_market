# frozen_string_literal: true

module Admin
  class StocksController < Admin::BaseController
    before_action :set_stock, only: [:edit, :update]

    def index # rubocop:disable Metrics/AbcSize, Metrics/PerceivedComplexity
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

      # Pagination
      page = params[:page].to_i
      page = 1 if page < 1
      pagination = paginate_array(symbols, page: page, per_page: 25)
      @symbols = pagination.items
      @pagination = pagination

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
      render json: { status: "queued", message: "Stock sync job has been queued" }
    end

    def sync_single
      symbol = params[:symbol]
      name = params[:name]
      category = params[:category]

      unless symbol && name && category
        render json: { status: "error", message: "Missing required parameters" }, status: :bad_request
        return
      end

      SingleStockImportJob.perform_later(symbol, name, category)
      render json: { status: "queued", message: "Import job queued for #{symbol}" }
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
