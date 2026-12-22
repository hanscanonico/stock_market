# frozen_string_literal: true

class IndicatorAlertsController < ApplicationController
  before_action :authenticate_user!, except: %i[index]
  before_action :set_alert, only: %i[destroy toggle]

  def index
    return unless user_signed_in?

    @pagy, @indicator_alerts = pagy(
      current_user.indicator_alerts.includes(:asset).order(created_at: :desc), raise_range_error: true
    )
    @alertable_configs = alertable_configs
  rescue Pagy::RangeError
    redirect_to indicator_alerts_path
  end

  def new
    @indicator_alert = IndicatorAlert.new(asset_id: params[:asset_id])
    @alertable_configs = alertable_configs
  end

  def create
    @indicator_alert = current_user.indicator_alerts.build(indicator_alert_params)

    if @indicator_alert.save
      Funnel::ActivateService.call(user: current_user, via: "indicator_alert")
      redirect_to indicator_alerts_path, notice: t("alerts.flash.created")
    else
      @alertable_configs = alertable_configs
      respond_to do |format|
        format.turbo_stream { render :new, status: :unprocessable_content }
        format.html         { render :new, status: :unprocessable_content }
      end
    end
  end

  def asset_options
    @filtered_assets = Asset.order(:name).in_category(params[:category])
    @selected_id = params[:selected].presence
    render partial: "asset_select", layout: false
  end

  def destroy
    @indicator_alert.destroy!
    @remaining = current_user.indicator_alerts.exists?

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to indicator_alerts_path, notice: t("alerts.flash.deleted") }
    end
  end

  def toggle
    # update_columns: a toggle must not be blocked by condition validations (e.g. a removed period).
    @indicator_alert.update_columns(active: !@indicator_alert.active, updated_at: Time.current)

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to indicator_alerts_path }
    end
  end

  private

  def set_alert
    @indicator_alert = current_user.indicator_alerts.find(params.expect(:id))
  end

  def alertable_configs
    IndicatorConfig::REGISTRY.values
  end

  def indicator_alert_params
    params.expect(
      indicator_alert: [
        :asset_id, :indicator_kind, :period, :output,
        :comparator, :threshold,
        :compare_kind, :compare_period, :compare_output,
        :repeat, :cooldown_hours,
        { params: {} }
      ]
    )
  end
end
