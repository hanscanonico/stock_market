# frozen_string_literal: true

class StocksController < ApplicationController
  def index
    @search_query = index_params[:search]
    @stocks = Stock.order(:symbol)

    return if @search_query.blank?

    @stocks = @stocks.search(@search_query)
  end

  def show
    @stock = Stock.find(show_params[:id])
    @start_date = parse_date(show_params[:start_date])
    @end_date = parse_date(show_params[:end_date])
    @compare_with_id = show_params[:compare_with]
    @stocks = Stock.where.not(id: @stock.id).order(:name)

    @stock_values = @stock.stock_values
                          .by_date_range(@start_date, @end_date)

    @comparison_stock = Stock.find_by(id: @compare_with_id) if @compare_with_id.present?
    @comparison_stock_values = @comparison_stock&.stock_values
                                                &.by_date_range(@start_date, @end_date)

    @chart_data = ChartDataBuilder.new(
      stock: @stock,
      stock_values: @stock_values,
      comparison_stock: @comparison_stock,
      comparison_stock_values: @comparison_stock_values
    ).call

    title = "#{@stock.symbol} Stock Price Chart"
    title += " vs #{@comparison_stock.symbol}" if @comparison_stock

    @chart_options = ChartOptionsBuilder.call(
      type: :stock_price,
      title: title,
      y_axis_label: "Price ($)",
      begin_at_zero: false,
      enable_zoom: true
    )

    @comparison_stats = build_comparison_stats if @comparison_stock && @comparison_stock_values.present?
    respond_to(&:html)
  end

  private

  def index_params
    params.permit(:search)
  end

  def show_params
    params.permit(:id, :start_date, :end_date, :compare_with)
  end

  def parse_date(date_string)
    return nil if date_string.blank?

    Date.parse(date_string)
  rescue ArgumentError
    nil
  end

  def build_comparison_stats
    StockComparisonStatsCalculator.new(
      main_stock_values: @stock_values,
      comparison_stock_values: @comparison_stock_values
    ).call
  end
end
