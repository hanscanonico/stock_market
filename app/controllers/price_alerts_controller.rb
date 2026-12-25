# frozen_string_literal: true

# Listed with the indicator alerts, on their page.
class PriceAlertsController < ApplicationController
  include QuoteRequests
  include RetiredAssets

  before_action :leave_retired_asset, only: :new
  before_action :ask_to_sign_up, only: :new, unless: -> { user_signed_in? || params[:member] == "true" }
  before_action :authenticate_user!
  before_action :find_alert, only: %i[edit update destroy toggle]

  def new
    @price_alert = PriceAlert.new(params.permit(:asset_id, :price))
    @list = chosen_asset
    ask_as_the_page_opens { ask_for_list(@list) }
  end

  def edit
    return wait_for_another if @price_alert.reached?

    @list = chosen_asset
    ask_as_the_page_opens { ask_for_list(@list) }
  end

  def create
    @price_alert = current_user.price_alerts.build(params.expect(price_alert: %i[asset_id price]))
    @price_alert.arm(newest_price)

    if save
      Funnel::ActivateService.call(user: current_user, via: "price_alert")
      redirect_to indicator_alerts_path, notice: waiting_notice
    else
      @list = chosen_asset
      render :new, status: :unprocessable_content
    end
  end

  # It can go off while its form is open, or during the request.
  def update
    typed = params.expect(price_alert: [:price])[:price]
    saved = @price_alert.with_lock { @price_alert.reached? ? :too_late : change_price(typed) }
    return wait_for_another(price: typed) if saved == :too_late
    return redirect_to(indicator_alerts_path, notice: changed_notice, status: :see_other) if saved

    @list = chosen_asset
    render :edit, status: :unprocessable_content
  end

  def destroy
    @price_alert.destroy!
    redirect_to indicator_alerts_path, notice: t("alerts.flash.deleted"), status: :see_other
  end

  def toggle
    if @price_alert.reached?
      redirect_to indicator_alerts_path, status: :see_other
    elsif @price_alert.active?
      @price_alert.update_columns(active: false, updated_at: Time.current)
      redirect_to indicator_alerts_path, notice: t("price_alerts.flash.paused"), status: :see_other
    else
      resume
    end
  end

  private

  def resume
    @price_alert.arm(newest_price)
    if save
      redirect_to indicator_alerts_path, notice: waiting_notice, status: :see_other
    else
      redirect_to indicator_alerts_path, alert: @price_alert.errors.full_messages.to_sentence, status: :see_other
    end
  end

  def change_price(typed)
    @price_alert.change_price(typed, newest_price)
    @price_alert.save
  end

  def wait_for_another(**filled_in)
    gone_off = t("price_alerts.flash.too_late", outcome: helpers.price_alert_outcome(@price_alert))
    redirect_to new_price_alert_path(asset_id: @price_alert.asset_id, **filled_in), notice: gone_off, status: :see_other
  end

  # Two requests at once must not both fit under the free plan's limit.
  def save = current_user.with_lock { @price_alert.save }

  def chosen_asset = LiveQuotes::PriceList.new([@price_alert.asset].compact, extended_hours: false)

  def find_alert
    @price_alert = current_user.price_alerts.find(params.expect(:id))
  end

  def newest_price
    @price_alert.asset && LiveQuotes::InstrumentPrice.build(asset: @price_alert.asset)
  end

  def changed_notice = @price_alert.active? ? waiting_notice : t("price_alerts.flash.changed_while_paused")

  def waiting_notice
    t("price_alerts.flash.#{@price_alert.direction}", name: @price_alert.asset.processed_name,
                                                      price: helpers.price_alert_price(@price_alert))
  end

  # The alert is still filled in after signing up or in.
  def ask_to_sign_up
    store_location_for(:user, new_price_alert_path(params.permit(:asset_id, :price)))
    redirect_to new_user_registration_path, notice: t("gates.alert_waiting")
  end
end
