# frozen_string_literal: true

module Assistant
  # What answers say of indicator alerts, with where the indicators of each stood at the last daily close.
  class IndicatorAlertFacts
    include Formatting

    def initialize(alerts)
      @alerts = alerts
      @values = IndicatorAlerts::CurrentValues.build(alerts: alerts)
    end

    def rows = @alerts.map { |alert| row(alert) }

    private

    def row(alert)
      line = @values.for(alert)
      AssetFacts.identity(alert.asset).merge(
        goes_off_if: helpers.alert_condition_summary(alert),
        checked: alert.during_session? ? "during the session and at the close" : "at the daily close",
        goes_off: alert.repeat? ? "each time" : "once",
        status: alert.active? ? "active" : "paused", paused_because: AlertFacts.why_paused(alert),
        stands_at: helpers.alert_current_values(line), as_of: line.bar_date, set_on: alert.created_at.to_date,
        last_went_off: alert.last_triggered_bar_on, value_then: AssetFacts.figure(alert.last_value)
      ).compact
    end
  end
end
