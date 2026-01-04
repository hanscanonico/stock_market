# frozen_string_literal: true

class StocksController < ApplicationController
  include DateParsing

  def index
    @search_query = index_params[:search]
    stocks = Stock.order(:symbol)

    stocks = stocks.search(@search_query) if @search_query.present?

    @pagy, @stocks = pagy(stocks)
  end

  def show
    load_stock_data
    load_comparison_data
    build_chart_data
    build_chart_options
    build_comparison_stats_if_needed
    build_price_statistics
    respond_to(&:html)
  end

  private

  def index_params
    params.permit(:search)
  end

  def show_params
    params.permit(:id, :start_date, :end_date, :compare_with)
  end

  def load_stock_data
    @stock = Stock.find(show_params[:id])
    @start_date = parse_date(show_params[:start_date])
    @end_date = parse_date(show_params[:end_date])
    @stocks = Stock.where.not(id: @stock.id).order(:name)
    @stock_values = @stock.stock_values.by_date_range(@start_date, @end_date)
  end

  def load_comparison_data
    @compare_with_id = show_params[:compare_with]
    return if @compare_with_id.blank?

    @comparison_stock = Stock.find_by(id: @compare_with_id)
    @comparison_stock_values = @comparison_stock&.stock_values&.by_date_range(@start_date, @end_date)
  end

  def build_chart_data
    @chart_data = ChartDataBuilder.new(
      stock: @stock,
      stock_values: @stock_values,
      comparison_stock: @comparison_stock,
      comparison_stock_values: @comparison_stock_values
    ).call
  end

  def build_chart_options
    title = build_chart_title
    @chart_options = ChartOptionsBuilder.call(
      type: :stock_price,
      title: title,
      y_axis_label: "Price ($)",
      begin_at_zero: false,
      enable_zoom: true
    )
  end

  def build_chart_title
    title = "#{@stock.symbol} Stock Price Chart"
    title += " vs #{@comparison_stock.symbol}" if @comparison_stock
    title
  end

  def build_comparison_stats_if_needed
    return unless @comparison_stock && @comparison_stock_values.present?

    @comparison_stats = build_comparison_stats
  end

  def build_price_statistics
    return unless @stock_values.size > 1

    first_price = @stock_values.first.close
    last_price = @stock_values.last.close
    price_change = last_price - first_price
    percent_change = first_price.zero? ? 0 : (price_change / first_price * 100)

    @price_stats = {
      first_price: first_price,
      last_price: last_price,
      price_change: price_change,
      percent_change: percent_change
    }
  end

  def build_comparison_stats
    StockComparisonStatsCalculator.new(
      main_stock_values: @stock_values,
      comparison_stock_values: @comparison_stock_values
    ).call
  end
end
