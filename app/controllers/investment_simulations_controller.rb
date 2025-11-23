# frozen_string_literal: true

class InvestmentSimulationsController < ApplicationController
  def index
    @stocks = Stock.all
    @amount = params[:amount]&.to_f
    @start_date = parse_date(params[:start_date])
    @end_date = parse_date(params[:end_date])
    @frequency = params[:frequency] ||= "monthly"
    @stock_id = params[:stock_id]
    @comparison_stock_id = params[:comparison_stock_id]

    return unless @amount&.positive? && @start_date && @stock_id.present?

    @stock = Stock.find_by(id: @stock_id)
    return unless @stock

    @comparison_stock = Stock.find_by(id: @comparison_stock_id) if @comparison_stock_id.present?

    @result = InvestmentSimulationCalculator.new(
      stock: @stock,
      amount: @amount,
      start_date: @start_date,
      end_date: @end_date,
      frequency: @frequency,
      comparison_stock: @comparison_stock
    ).call

    @chart_data = @result&.dig(:chart_data)
    @chart_options = chart_options if @chart_data
  end

  private

  def parse_date(date_string)
    return nil if date_string.blank?

    Date.parse(date_string)
  rescue ArgumentError
    nil
  end

  def chart_options
    title = "Investment Growth Over Time"
    title += " - #{@stock.name} vs #{@comparison_stock.name}" if @comparison_stock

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
            text: "Amount ($)"
          },
          beginAtZero: true
        }
      },
      plugins: {
        title: {
          display: true,
          text: title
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
