# frozen_string_literal: true

module Assistant
  class ListIndicatorAlerts < Tool
    include AlertLimit

    MOST = 50

    tool_name "list_indicator_alerts"
    title "Read the indicator alerts"
    description "The user's alerts on technical indicators, and where each stood at the last daily close."
    takes
    annotations(**READS)

    def answer
      alerts = user.indicator_alerts.includes(:asset).order(created_at: :desc)
      total = alerts.count
      { total: total, note: note_beyond(MOST, total), active_alerts: active_alerts,
        alerts: IndicatorAlertFacts.new(alerts.first(MOST)).rows }.compact
    end
  end
end
