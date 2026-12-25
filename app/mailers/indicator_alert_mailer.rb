# frozen_string_literal: true

class IndicatorAlertMailer < ApplicationMailer
  helper :application, :indicator_alerts, :instrument_prices, :live_quotes

  # By ids: an alert deleted or changed since then must not hold back the others.
  # +prices+ are those that set the alerts off before the close, as { asset_id:, price:, at: }.
  def triggered(user, alert_ids, prices = [])
    alerts = user.indicator_alerts.gone_off.where(id: alert_ids).includes(:asset).order(:id).to_a
    return if alerts.empty?

    @email = IndicatorAlerts::FiredEmail.build(alerts: alerts, prices: prices)
    recurring_mail("indicator_alerts", user, subject: ApplicationController.helpers.alert_email_subject(@email))
  end
end
