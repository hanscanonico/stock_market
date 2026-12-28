# frozen_string_literal: true

# For either kind of alert.
module AlertsHelper
  def alert_condition(alert) = alert.is_a?(PriceAlert) ? price_alert_condition(alert) : alert_condition_summary(alert)

  def words_on_alert(alert, words) = words_on("#{alert.asset.common_name}, #{alert_condition(alert)}", words)

  def paused_by_plan_note(alert)
    tag.span(t("alerts.paused_by_plan", count: alert.plan_keeps), class: "text-xs text-muted") if alert.plan_keeps
  end
end
