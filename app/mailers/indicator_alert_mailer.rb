# frozen_string_literal: true

class IndicatorAlertMailer < ApplicationMailer
  helper :indicator_alerts

  def triggered(user, triggered_alerts)
    @user = user
    @triggered_alerts = triggered_alerts
    mail(to: user.email, subject: t("indicator_alert_mailer.triggered.subject", count: triggered_alerts.size))
  end
end
