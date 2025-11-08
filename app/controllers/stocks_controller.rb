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
    @comparison_stats = comparison_stats if @comparison_stock && @comparison_stock_values.present?
    respond_to(&:html)
  end

  def chart_data
    # Build base labels from main stock
    labels = @stock_values.map { |v| v.date.strftime("%Y-%m-%d") }

    # Build datasets
    datasets = [{
      label: @stock.name,
      data: @stock_values.map(&:close),
      borderColor: "rgb(75, 192, 192)",
      backgroundColor: "rgba(75, 192, 192, 0.2)",
      tension: 0.1,
      fill: false
    }]

    # Add comparison stock if selected
    if @comparison_stock && @comparison_stock_values.present?
      # Align comparison data with main stock dates
      comparison_data = align_comparison_data(@stock_values, @comparison_stock_values)

      datasets << {
        label: @comparison_stock.name,
        data: comparison_data,
        borderColor: "rgb(255, 99, 132)",
        backgroundColor: "rgba(255, 99, 132, 0.2)",
        tension: 0.1,
        fill: false
      }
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

  def align_comparison_data(main_stock_values, comparison_stock_values)
    comparison_by_date = comparison_stock_values.index_by(&:date)
    main_stock_values.map do |main_value|
      date = main_value.date
      comparison_value = comparison_by_date[date]

      comparison_value&.close
    end
  end

  def comparison_stats
    return nil unless @stock_values.many? && @comparison_stock_values.many?

    main_first = @stock_values.first.close
    main_last = @stock_values.last.close
    main_change = main_last - main_first
    main_percent = (main_change / main_first * 100)

    comp_first = @comparison_stock_values.first.close
    comp_last = @comparison_stock_values.last.close
    comp_change = comp_last - comp_first
    comp_percent = (comp_change / comp_first * 100)

    performance_diff = main_percent - comp_percent
    price_diff = main_last - comp_last

    {
      main: {
        first_price: main_first,
        last_price: main_last,
        change: main_change,
        percent_change: main_percent
      },
      comparison: {
        first_price: comp_first,
        last_price: comp_last,
        change: comp_change,
        percent_change: comp_percent
      },
      difference: {
        performance: performance_diff,
        price: price_diff
      }
    }
  end
end
