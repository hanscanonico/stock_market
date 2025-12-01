# frozen_string_literal: true

class InvestmentSimulationsController < ApplicationController
  before_action :set_params, only: :index
  def index
    @stocks = Stock.all

    @stock = Stock.find_by(id: @stock_id)
    return unless @stock

    @comparison_stock = Stock.find_by(id: @comparison_stock_id) if @comparison_stock_id.present?

    main_result = InvestmentSimulationCalculator.new(
      stock: @stock,
      amount: @amount,
      start_date: @start_date,
      end_date: @end_date,
      frequency: @frequency
    ).call

    @result = if @comparison_stock && main_result
                InvestmentSimulationComparison.new(
                  main_result: main_result,
                  comparison_stock: @comparison_stock,
                  amount: @amount,
                  start_date: @start_date,
                  end_date: @end_date,
                  frequency: @frequency
                ).call
              else
                main_result
              end

    @chart_data = @result&.dig(:chart_data)
    return unless @chart_data

    @chart_options = chart_options
  end

  private

  def set_params
    @amount = index_params[:amount]&.to_f
    @start_date = parse_date(index_params[:start_date])
    @end_date = parse_date(index_params[:end_date])
    @frequency = index_params[:frequency] ||= "monthly"
    @stock_id = index_params[:stock_id]
    @comparison_stock_id = index_params[:comparison_stock_id]
    @quick_select_base_params = quick_select_base_params
  end

  def quick_select_base_params
    {
      stock_id: @stock_id,
      comparison_stock_id: @comparison_stock_id,
      amount: @amount,
      frequency: @frequency
    }.compact
  end

  def index_params
    params.permit(:amount, :start_date, :end_date, :frequency, :stock_id, :comparison_stock_id)
  end

  def parse_date(date_string)
    return nil if date_string.blank?

    Date.parse(date_string)
  rescue ArgumentError
    nil
  end

  def valid_params?
    @amount&.positive? && @start_date && @stock_id.present? && @frequency.present?
  end

  def chart_title
    title = "Investment Growth Over Time"
    title += " - #{@stock.name} vs #{@comparison_stock.name}" if @comparison_stock
    title
  end

  def chart_options
    ChartOptionsBuilder.call(
      type: :investment_simulation,
      title: chart_title,
      y_axis_label: "Amount ($)",
      begin_at_zero: true,
      enable_zoom: false
    )
  end
end
