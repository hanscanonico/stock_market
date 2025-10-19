# frozen_string_literal: true

class StocksController < ApplicationController
  def index
    @stocks = Stock.includes(:stock_values).order(:symbol)
  end

  def show
    @stock = Stock.find(params[:id])
    @start_date = parse_date(params[:start_date])
    @end_date = parse_date(params[:end_date])
    @stock_values = @stock.stock_values
                          .order(:date)
                          .by_date_range(@start_date, @end_date)
    @chart_data = chart_data
    @chart_options = chart_options
    respond_to(&:html)
  end

  def chart_data
    {
      labels: @stock_values.map { |v| v.date.strftime("%Y-%m-%d") },
      datasets: [{
        label: "#{@stock.symbol} - Close Price",
        data: @stock_values.map(&:close),
        borderColor: "rgb(75, 192, 192)",
        backgroundColor: "rgba(75, 192, 192, 0.2)",
        tension: 0.1,
        fill: false
      }]
    }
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
    {
      display: true,
      text: "#{@stock.symbol} Stock Price Chart"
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
end
