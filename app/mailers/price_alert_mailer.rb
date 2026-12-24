# frozen_string_literal: true

class PriceAlertMailer < ApplicationMailer
  helper :application, :instrument_prices, :live_quotes, :price_alerts

  # By ids: an alert deleted since then must not hold back the others.
  def reached(user, alert_ids)
    @alerts = user.price_alerts.where(id: alert_ids).includes(:asset).order(:id).to_a
    return if @alerts.empty?

    recurring_mail("indicator_alerts", user, subject: ApplicationController.helpers.price_alerts_subject(@alerts))
  end
end
