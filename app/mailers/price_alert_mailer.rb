# frozen_string_literal: true

class PriceAlertMailer < ApplicationMailer
  helper :application, :instrument_prices, :live_quotes, :price_alerts

  def reached(user, alerts)
    @alerts = alerts
    recurring_mail("indicator_alerts", user, subject: ApplicationController.helpers.price_alerts_subject(alerts))
  end
end
