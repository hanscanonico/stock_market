# frozen_string_literal: true

class StocksController < ApplicationController
  def index
    @stocks = Stock.includes(:stock_values).order(:symbol)
  end

  def show
    @stock = Stock.find(params[:id])
    @stock_values = @stock.stock_values
                          .order(:date)
                          .limit(100) # Limit to last 100 days for performance
    @chart_data = chart_data
    @chart_options = chart_options
    respond_to(&:html)
  end

  private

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
      interaction: {
        intersect: false,
        mode: "index"
      },
      scales: {
        x: {
          display: true,
          title: {
            display: true,
            text: "Date"
          }
        },
        y: {
          display: true,
          title: {
            display: true,
            text: "Price ($)"
          },
          beginAtZero: false
        }
      },
      plugins: {
        title: {
          display: true,
          text: "#{@stock.symbol} Stock Price Chart"
        },
        legend: {
          display: true,
          position: "top"
        },
        tooltip: {
          mode: "index",
          intersect: false
        }
      }
    }
  end
end
