# frozen_string_literal: true

class StockShowPresenter
  include DateParsing

  attr_reader :stock, :stock_values, :comparison_stock, :comparison_stock_values,
              :chart_data, :chart_options, :comparison_stats, :price_stats,
              :stocks, :start_date, :end_date, :compare_with_id

  def initialize(params:)
    @params = params
  end

  def call
    load_stock_data
    load_comparison_data
    build_chart_data
    build_chart_options
    build_comparison_stats_if_needed
    build_price_statistics
    self
  end

  private

  attr_reader :params

  def load_stock_data
    @stock = Stock.find(params[:id])
    @start_date = parse_date(params[:start_date])
    @end_date = parse_date(params[:end_date])
    @stocks = Stock.where.not(id: @stock.id).order(:name)
    @stock_values = @stock.stock_values.by_date_range(@start_date, @end_date)
  end

  def load_comparison_data
    @compare_with_id = params[:compare_with]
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
