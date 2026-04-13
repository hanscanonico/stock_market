# frozen_string_literal: true

class InvestmentSimulationsController < ApplicationController
  include DateParsing

  before_action :set_params, only: :index
  before_action :set_rate_limit_status, only: :index
  before_action :check_simulation_authorization, only: :index, if: :performing_simulation?

  def asset_options
    category = params[:category]
    @assets = AllAsset.order(:name)
    @assets = @assets.by_type(category) if category.present? && category != "all"
    @asset_symbol = params[:selected]
    @comparison_asset_symbol = params[:comparison_selected]
    render partial: "asset_selects", layout: false
  end

  def index
    load_all_assets
    load_selected_asset
    gate_simulation_comparison

    return unless @asset

    load_selected_comparison_asset
    run_simulation
    handle_guest_tracking
    prepare_chart_data
    @simulation_error = simulation_error_reason if @result.nil?
  end

  private

  def set_params
    @amount = resolve_amount
    @start_date = parse_date(index_params[:start_date])
    @end_date = parse_date(index_params[:end_date])
    @frequency = index_params[:frequency] ||= "monthly"
    @asset_symbol = index_params[:asset_symbol]
    @comparison_asset_symbol = index_params[:comparison_asset_symbol]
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
                alert: I18n.t("flash.admin.simulation_limit", limit: Ability::DAILY_SIMULATION_LIMIT)
  end

  def performing_simulation?
    @asset_symbol.present? && @amount.present? && @start_date.present?
  end

  def quick_select_base_params
    {
      asset_symbol: @asset_symbol,
      comparison_asset_symbol: @comparison_asset_symbol,
      amount: @amount,
      frequency: @frequency
    }.compact
  end

  def index_params
    params.permit(:amount, :custom_amount, :start_date, :end_date, :frequency, :asset_symbol, :comparison_asset_symbol)
  end

  def chart_title
    title = "Investment Growth Over Time"
    title += " - #{@asset.name} vs #{@comparison_asset.name}" if @comparison_asset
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

  def gate_simulation_comparison
    return unless @comparison_asset_symbol.present? && cannot?(:compare_simulation, :investment)

    @comparison_locked = true
    @comparison_asset_symbol = nil
  end

  def load_all_assets
    @assets = AllAsset.order(:name)
  end

  def load_selected_asset
    @asset = Asset.find_by_symbol(@asset_symbol) if @asset_symbol.present?
  end

  def load_selected_comparison_asset
    @comparison_asset = Asset.find_by_symbol(@comparison_asset_symbol) if @comparison_asset_symbol.present?
  end

  def run_simulation
    main_result = InvestmentSimulationCalculator.call(
      asset: @asset,
      amount: @amount,
      start_date: @start_date,
      end_date: @end_date,
      frequency: @frequency
    )

    @result = if @comparison_asset && main_result
                InvestmentSimulationComparison.call(
                  main_result: main_result,
                  comparison_asset: @comparison_asset,
                  amount: @amount,
                  start_date: @start_date,
                  end_date: @end_date,
                  frequency: @frequency
                )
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

  def simulation_error_reason
    return :no_amount unless @amount.present? && @amount.positive?
    return :no_start_date if @start_date.blank?
    return :start_after_end if @start_date > (@end_date || Date.current)

    :no_data
  end
end
