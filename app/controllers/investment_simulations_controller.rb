# frozen_string_literal: true

class InvestmentSimulationsController < ApplicationController
  include DateParsing

  before_action :set_params, only: :index
  before_action :set_rate_limit_status, only: :index
  before_action :check_simulation_authorization, only: :index, if: :performing_simulation?

  def index
    load_all_stocks
    load_selected_stock

    return unless @stock

    load_selected_comparison_stock
    run_simulation
    handle_guest_tracking
    prepare_chart_data
  end

  private

  def set_params
    @amount = resolve_amount
    @start_date = parse_date(index_params[:start_date])
    @end_date = parse_date(index_params[:end_date])
    @frequency = index_params[:frequency] ||= "monthly"
    @stock_id = index_params[:stock_id]
    @comparison_stock_id = index_params[:comparison_stock_id]
    @quick_select_base_params = quick_select_base_params
  end

  def resolve_amount
    if index_params[:amount] == "custom"
      index_params[:custom_amount]&.to_f
    else
      index_params[:amount]&.to_f
    end
  end

  def set_rate_limit_status
    @simulation_limit_reached = simulation_limit_reached?
    @remaining_simulations = remaining_simulations
  end

  def check_simulation_authorization
    ability = Ability.new(current_user, simulation_count: simulation_count)
    return if ability.can?(:simulate, :investment)

    redirect_to new_user_session_path,
                alert: "You've reached your daily limit of #{Ability::DAILY_SIMULATION_LIMIT} simulations. " \
                       "Please sign up for an account to continue."
  end

  def performing_simulation?
    @stock_id.present? && @amount.present? && @start_date.present?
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
    params.permit(:amount, :custom_amount, :start_date, :end_date, :frequency, :stock_id, :comparison_stock_id)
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

  def load_all_stocks
    @stocks = Stock.all
  end

  def load_selected_stock
    @stock = @stocks.find_by(id: @stock_id)
  end

  def load_selected_comparison_stock
    @comparison_stock = @stocks.find_by(id: @comparison_stock_id) if @comparison_stock_id.present?
  end

  def run_simulation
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
  end

  def prepare_chart_data
    @chart_data = @result&.dig(:chart_data)
    return unless @chart_data

    @chart_options = chart_options
  end

  def handle_guest_tracking
    increment_simulation_count if @result.present? && !user_signed_in?
  end
end
