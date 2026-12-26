# frozen_string_literal: true

class InvestmentSimulationsController < ApplicationController
  include QuoteRequests
  include SimulationTracking

  MAX_RETURN_PATH = 1500 # as in Arena::BacktestsController

  before_action :set_sim, only: :index
  before_action :check_simulation_authorization, only: :index, if: -> { @sim.asked? }

  # For both pickers of the form, which ask for them once opened.
  def asset_options
    expires_in 1.hour
    render json: helpers.asset_picker_json(Asset.buyable.in_search_order)
  end

  def index
    return unless @sim.result

    count_simulation(@sim.fingerprint) if @sim.asked? && !user_signed_in?
    ask_as_the_page_opens { ask_for_list(@sim.live_prices) }
  end

  private

  def set_sim
    @sim = Investments::SimulationPage.build(params: params)
  end

  def check_simulation_authorization
    ability = Ability.new(current_user, simulation_count: simulation_count)
    return if ability.can?(:simulate, :investment) || simulation_counted?(@sim.fingerprint)

    return_here_after_sign_in
    redirect_to new_user_session_path,
                alert: I18n.t("flash.admin.simulation_limit", limit: Entitlement::GUEST_DAILY_SIMULATIONS)
  end

  def return_here_after_sign_in
    asked_for = investment_simulations_path(@sim.asked)
    store_location_for(:user, asked_for.size <= MAX_RETURN_PATH ? asked_for : investment_simulations_path)
  end
end
