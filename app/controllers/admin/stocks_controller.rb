# frozen_string_literal: true

module Admin
  class StocksController < Admin::BaseController
    before_action :set_stock, only: [:edit, :update]

    def index
      @stocks = Stock.order(:symbol)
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

    private

    def set_stock
      @stock = Stock.find(params[:id])
    end

    def stock_params
      params.expect(stock: [:custom_name])
    end
  end
end
