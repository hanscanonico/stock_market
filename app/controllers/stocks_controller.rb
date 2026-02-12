# frozen_string_literal: true

class StocksController < ApplicationController
  include DateParsing

  def index
    @search_query = index_params[:search]
    @selected_category = index_params[:category] || "all"
    @categories = Stock.categories.keys.map(&:to_s)

    stocks = Stock.includes(:latest_stock_value).order(:symbol)
    stocks = stocks.search(@search_query) if @search_query.present?
    stocks = stocks.by_category(@selected_category) if @selected_category.present?

    @pagy, @stocks = pagy(stocks)
  end

  def show
    load_data
    build_data
  end

  private

  def index_params
    params.permit(:search, :category)
  end

  def show_params
    params.permit(:id, :start_date, :end_date, :compare_with)
  end

  def load_data
    load_stock_data
    load_comparison_data
  end

  def build_data
    build_chart_data
    build_chart_options
    build_comparison_stats_if_needed
    build_price_statistics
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

    @comparison_stats = StockComparisonStatsCalculator.new(
      main_stock_values: @stock_values,
      comparison_stock_values: @comparison_stock_values
    ).call
  end

  def build_price_statistics
    return unless @stock_values.size > 1

    @price_stats = PriceStatsCalculator.call(@stock_values)
  end
end
