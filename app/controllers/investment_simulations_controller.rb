# frozen_string_literal: true

class InvestmentSimulationsController < ApplicationController
  include QuoteRequests
  include SimulationTracking

  MAX_RETURN_PATH = 1500 # as in Arena::BacktestsController

  before_action :set_sim, only: :index
  before_action :check_simulation_authorization, only: :index, if: -> { @sim.performing_simulation? }

  def asset_options
    assets = Asset.buyable.in_category(params[:category]).in_name_order

    render partial: "asset_selects", layout: false, locals: {
      assets: assets,
      asset_symbol: params[:selected],
      comparison_asset_symbol: params[:comparison_selected]
    }
  end

  def index
    return if @sim.result.blank?

    increment_simulation_count unless user_signed_in?
    ask_as_the_page_opens { ask_for_list(@sim.live_prices) }
  end

  private

  def set_sim
    @sim = Investments::SimulationPage.build(params: index_params)
  end

  def check_simulation_authorization
    ability = Ability.new(current_user, simulation_count: simulation_count)
    return if ability.can?(:simulate, :investment)

    return_here_after_sign_in
    redirect_to new_user_session_path,
                alert: I18n.t("flash.admin.simulation_limit", limit: Entitlement::GUEST_DAILY_SIMULATIONS)
  end

  def return_here_after_sign_in
    asked_for = investment_simulations_path(index_params)
    store_location_for(:user, asked_for.size <= MAX_RETURN_PATH ? asked_for : investment_simulations_path)
  end

  def index_params
    params.permit(:amount, :start_date, :end_date, :frequency, :asset_symbol, :comparison_asset_symbol)
  end
end
