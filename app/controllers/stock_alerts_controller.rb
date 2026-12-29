# frozen_string_literal: true

class StockAlertsController < ApplicationController
  before_action -> { return_after_sign_in(indicator_alerts_path) }, unless: :user_signed_in?

  def show
    @page = StockAlerts::ShowPage.build
  end
end
