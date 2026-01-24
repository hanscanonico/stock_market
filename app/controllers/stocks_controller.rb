# frozen_string_literal: true

class StocksController < ApplicationController
  def index
    @search_query = index_params[:search]
    stocks = Stock.order(:symbol)

    stocks = stocks.search(@search_query) if @search_query.present?

    @pagy, @stocks = pagy(stocks)
  end

  def show
    presenter = StockShowPresenter.new(params: show_params).call

    @stock = presenter.stock
    @stock_values = presenter.stock_values
    @stocks = presenter.stocks
    @start_date = presenter.start_date
    @end_date = presenter.end_date
    @compare_with_id = presenter.compare_with_id
    @comparison_stock = presenter.comparison_stock
    @comparison_stock_values = presenter.comparison_stock_values
    @chart_data = presenter.chart_data
    @chart_options = presenter.chart_options
    @comparison_stats = presenter.comparison_stats
    @price_stats = presenter.price_stats

    respond_to(&:html)
  end

  private

  def index_params
    params.permit(:search)
  end

  def show_params
    params.permit(:id, :start_date, :end_date, :compare_with)
  end
end
