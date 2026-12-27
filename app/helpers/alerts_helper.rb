# frozen_string_literal: true

# For either kind of alert.
module AlertsHelper
  def alert_condition(alert) = alert.is_a?(PriceAlert) ? price_alert_condition(alert) : alert_condition_summary(alert)

  def paused_by_plan_note(alert)
    limit = Entitlement.active_alert_limit(alert.user) if alert.paused_by_plan?
    tag.span(t("alerts.paused_by_plan", count: limit), class: "text-xs text-muted") if limit
  end
end
