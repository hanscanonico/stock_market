# frozen_string_literal: true

class IndicatorAlertMailer < ApplicationMailer
  helper :application, :indicator_alerts, :instrument_prices, :live_quotes

  # +prices+ are those that set the alerts off before the close, as { asset_id:, price:, at: }.
  def triggered(user, alerts, prices = [])
    @email = IndicatorAlerts::FiredEmail.build(alerts: alerts, prices: prices)
    recurring_mail("indicator_alerts", user, subject: ApplicationController.helpers.alert_email_subject(@email))
  end
end
