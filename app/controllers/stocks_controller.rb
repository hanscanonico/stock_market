# frozen_string_literal: true

class StocksController < ApplicationController
  def index
    @search_query = params[:search]
    @stocks = Stock.order(:symbol)

    return if @search_query.blank?

    @stocks = @stocks.search(@search_query)
  end

  def show
    @stock = Stock.find(params[:id])
    @start_date = parse_date(params[:start_date])
    @end_date = parse_date(params[:end_date])
    @compare_with_id = params[:compare_with]
    @stocks = Stock.where.not(id: @stock.id).order(:name)

    @stock_values = @stock.stock_values
                          .by_date_range(@start_date, @end_date)

    @comparison_stock = Stock.find_by(id: @compare_with_id) if @compare_with_id.present?
    @comparison_stock_values = @comparison_stock&.stock_values
                                                &.by_date_range(@start_date, @end_date)

    @chart_data = chart_data
    @chart_options = chart_options
    @comparison_stats = build_comparison_stats if @comparison_stock && @comparison_stock_values.present?
    respond_to(&:html)
  end

  def chart_data
    # If comparing stocks, only show dates where both have values
    if @comparison_stock && @comparison_stock_values.present?
      filtered_data = filter_to_common_dates
      labels = filtered_data[:dates].map { |date| date.strftime("%Y-%m-%d") }
      datasets = [
        ChartDatasetBuilder.build(label: @stock.name, data: filtered_data[:main_prices], type: :main),
        ChartDatasetBuilder.build(label: @comparison_stock.name, data: filtered_data[:comparison_prices],
                                  type: :comparison)
      ]
    else
      # No comparison - show all main stock data
      labels = @stock_values.map { |v| v.date.strftime("%Y-%m-%d") }
      datasets = [
        ChartDatasetBuilder.build(label: @stock.name, data: @stock_values.map(&:close), type: :main)
      ]
    end

    { labels: labels, datasets: datasets }
  end

  def chart_options
    {
      responsive: true,
      maintainAspectRatio: false,
      interaction: chart_interaction_options,
      scales: chart_scales_options,
      plugins: chart_plugins_options
    }
  end

  def chart_interaction_options
    {
      intersect: false,
      mode: "index"
    }
  end

  def chart_scales_options
    {
      x: x_scale_options,
      y: y_scale_options
    }
  end

  def x_scale_options
    {
      display: true,
      title: {
        display: true,
        text: "Date"
      }
    }
  end

  def y_scale_options
    {
      display: true,
      title: {
        display: true,
        text: "Price ($)"
      },
      beginAtZero: false
    }
  end

  def chart_plugins_options
    {
      title: title_plugin_options,
      legend: legend_plugin_options,
      tooltip: tooltip_plugin_options,
      zoom: zoom_plugin_options
    }
  end

  def title_plugin_options
    title = "#{@stock.symbol} Stock Price Chart"
    title += " vs #{@comparison_stock.symbol}" if @comparison_stock
    {
      display: true,
      text: title
    }
  end

  def legend_plugin_options
    {
      display: true,
      position: "top"
    }
  end

  def tooltip_plugin_options
    {
      mode: "index",
      intersect: false
    }
  end

  def zoom_plugin_options
    {
      zoom: {
        wheel: {
          enabled: true,
          speed: 0.1
        },
        pinch: {
          enabled: true
        },
        mode: "x"
      },
      pan: {
        enabled: true,
        mode: "x"
      },
      limits: {
        x: { min: "original", max: "original" }
      }
    }
  end

  private

  def parse_date(date_string)
    return nil if date_string.blank?

    Date.parse(date_string)
  rescue ArgumentError
    nil
  end

  def filter_to_common_dates
    main_by_date = @stock_values.index_by(&:date)
    comparison_by_date = @comparison_stock_values.index_by(&:date)

    # Find dates where both stocks have values
    common_dates = main_by_date.keys & comparison_by_date.keys
    common_dates = common_dates.sort

    {
      dates: common_dates,
      main_prices: common_dates.map { |date| main_by_date[date].close },
      comparison_prices: common_dates.map { |date| comparison_by_date[date].close }
    }
  end

  def build_comparison_stats
    StockComparisonStatsCalculator.new(
      main_stock_values: @stock_values,
      comparison_stock_values: @comparison_stock_values
    ).call
  end
end
