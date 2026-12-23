# frozen_string_literal: true

class StockAlertsController < ApplicationController
  before_action :return_to_own_alerts, unless: :user_signed_in?

  def show
    @page = StockAlerts::ShowPage.build
  end

  private

  # Signing in from here opens the member's alerts, unless a page they left earlier is waiting.
  def return_to_own_alerts
    hovered = request.headers["X-Sec-Purpose"] == "prefetch"
    store_location_for(:user, indicator_alerts_path) unless hovered || session[stored_location_key_for(:user)].present?
  end
end
