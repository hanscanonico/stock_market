# frozen_string_literal: true

class PlanMailer < ApplicationMailer
  helper :alerts, :application, :indicator_alerts, :instrument_prices, :live_quotes, :price_alerts

  # Nothing if Pro is back since, or if no alert is paused any more.
  def pro_ended(user)
    @kept = Entitlement.active_alert_limit(user)
    @alerts = user.alerts_by_kind.flat_map { it.paused_by_plan.includes(:asset).to_a }.sort_by(&:created_at)
    mail(to: user.email, subject: default_i18n_subject(count: @alerts.size, kept: @kept)) if @kept && @alerts.any?
  end
end
