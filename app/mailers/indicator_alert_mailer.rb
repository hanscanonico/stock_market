# frozen_string_literal: true

class IndicatorAlertMailer < ApplicationMailer
  helper :indicator_alerts

  def triggered(user, alerts)
    @email = IndicatorAlerts::FiredEmail.build(alerts: alerts)
    mail(to: user.email, subject: ApplicationController.helpers.alert_email_subject(@email))
  end
end
