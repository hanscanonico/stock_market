# frozen_string_literal: true

module Admin
  class StocksController < Admin::BaseController
    before_action :set_stock, only: %i[edit update destroy]

    def index
      builder = Admin::StocksIndexBuilder.new(category_filter: params[:category]).call

      @pagy, @symbols = pagy_array(builder.symbols)
      @categories = builder.categories
      @selected_category = builder.selected_category
    end

    def edit; end

    def update
      if @stock.update(stock_params)
        redirect_to admin_stocks_path, notice: "Stock custom name updated successfully." # rubocop:disable Rails/I18nLocaleTexts
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if Stocks::DestroyService.call(@stock)
        redirect_to admin_stocks_path, notice: "Stock deleted successfully." # rubocop:disable Rails/I18nLocaleTexts
      else
        redirect_to admin_stocks_path, alert: "Failed to delete stock." # rubocop:disable Rails/I18nLocaleTexts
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
