# frozen_string_literal: true

class InvestmentSimulationsController < ApplicationController
  before_action :set_sim, only: :index
  before_action :set_rate_limit_status, only: :index
  before_action :check_simulation_authorization, only: :index, if: -> { @sim.performing_simulation? }

  def asset_options
    category = params[:category]
    assets = Asset.order(:name)
    assets = assets.by_type(category) if category.present? && category != "all"

    render partial: "asset_selects", layout: false, locals: {
      assets: assets,
      asset_symbol: params[:selected],
      comparison_asset_symbol: params[:comparison_selected]
    }
  end

  def index
    increment_simulation_count if @sim.result.present? && !user_signed_in?
  end

  private

  def set_sim
    @sim = Investments::SimulationPage.build(params: index_params, ability: current_ability)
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

  def index_params
    params.permit(:amount, :start_date, :end_date, :frequency, :asset_symbol, :comparison_asset_symbol)
  end
end
