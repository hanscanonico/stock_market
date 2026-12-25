# frozen_string_literal: true

class IndicatorAlertsController < ApplicationController
  include QuoteRequests
  include RetiredAssets

  MAX_RETURN_PATH = 1500 # as in Arena::BacktestsController

  before_action :authenticate_user!, except: %i[index new preview]
  before_action :show_what_alerts_do, only: :index, unless: :user_signed_in?
  before_action :leave_retired_asset, only: :new
  before_action :ask_to_sign_up, only: :new, unless: :user_signed_in?
  before_action :set_alert, only: %i[edit update destroy toggle]
  before_action -> { leave_retired_asset(@indicator_alert.asset) }, only: %i[edit update]

  def index
    @pagy, @indicator_alerts = pagy(current_user.indicator_alerts.includes(:asset).order(created_at: :desc))
    @current_values = IndicatorAlerts::CurrentValues.build(alerts: @indicator_alerts)
    @price_alerts = current_user.price_alerts.includes(:asset).newest_first
    @list = LiveQuotes::PriceList.new([*@price_alerts, *@indicator_alerts].map(&:asset).uniq, extended_hours: false)
    @values_now = IndicatorAlerts::ValuesNow.build(alerts: @indicator_alerts, list: @list)
    @follows = current_user.arena_follows.current
    ask_as_the_page_opens { ask_for_list(@list) }
  end

  def new
    condition = Indicators::ReadyAlert.fetch(:rsi_oversold) unless condition_in_address?
    @indicator_alert = IndicatorAlert.new(prefilled_params.merge(condition.to_h))
    fill_in_form
    @filled_in = condition_in_address? && @preview.saveable?
  end

  def edit = fill_in_form

  # Of the form as it is being filled in. One left open keeps its figures once the session has ended.
  def preview
    return head(:no_content) unless user_signed_in?

    preview = IndicatorAlerts::Preview.build(IndicatorAlert.new(indicator_alert_params), saved: alert_named(:alert_id))
    render partial: "preview", locals: { preview: preview }, layout: false
  end

  def create
    @indicator_alert = current_user.indicator_alerts.build(indicator_alert_params)

    if current_user.with_lock { @indicator_alert.save }
      Funnel::ActivateService.call(user: current_user, via: "indicator_alert")
      redirect_to indicator_alerts_path, notice: t("alerts.flash.created")
    else
      refuse_form(:new)
    end
  end

  def update
    return refuse_form(:edit) unless @indicator_alert.change(indicator_alert_params.except(:asset_id, :params))

    notice = @indicator_alert.active? ? "alerts.flash.changed" : "alerts.flash.changed_while_paused"
    redirect_to indicator_alerts_path, notice: t(notice), status: :see_other
  end

  # For the picker of both kinds of alert, which asks for them once opened.
  def asset_options
    expires_in 1.hour
    render json: helpers.asset_picker_json(Asset.still_quoted.in_search_order, value: :id)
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
    refusal = current_user.with_lock { switch }
    return redirect_to(indicator_alerts_path, alert: refusal, status: :see_other) if refusal

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to indicator_alerts_path }
    end
  end

  private

  def fill_in_form
    @alertable_configs = IndicatorConfig::REGISTRY.values
    saved = alert_named(:id) if @indicator_alert.persisted?
    @preview = IndicatorAlerts::Preview.build(@indicator_alert, saved: saved)
  end

  def alert_named(param) = current_user.indicator_alerts.find_by(id: params[param].to_s)

  def refuse_form(page)
    fill_in_form
    render page, status: :unprocessable_content, formats: :html
  end

  # The reason it stays off, or nil. update_columns: a toggle must not be blocked by condition validations (e.g. a
  # removed period).
  def switch
    refusal = @indicator_alert.refusal_to_resume unless @indicator_alert.active?
    return refusal if refusal

    @indicator_alert.update_columns(active: !@indicator_alert.active, updated_at: Time.current)
    nil
  end

  def show_what_alerts_do = redirect_to(stock_alerts_path)

  # The alert a visitor was about to create is still filled in after signing up or in.
  def ask_to_sign_up
    filled_in = new_indicator_alert_path(prefilled_params)
    kept = filled_in.size <= MAX_RETURN_PATH
    store_location_for(:user, kept ? filled_in : new_indicator_alert_path)
    notice = kept && condition_in_address? ? "gates.alert_waiting" : "gates.alerts_signup"
    redirect_to new_user_registration_path, notice: t(notice)
  end

  def condition_in_address? = prefilled_params.key?(:indicator_kind)

  def prefilled_params
    params.permit(:asset_id, :indicator_kind, :period, :output, :comparator, :threshold,
                  :compare_kind, :compare_period, :compare_output)
  end

  def set_alert
    @indicator_alert = current_user.indicator_alerts.find(params.expect(:id))
  end

  def indicator_alert_params
    params.expect(
      indicator_alert: [
        :asset_id, :indicator_kind, :period, :output,
        :comparator, :threshold,
        :compare_kind, :compare_period, :compare_output,
        :repeat, :cooldown_hours, :during_session,
        { params: {} }
      ]
    )
  end
end
