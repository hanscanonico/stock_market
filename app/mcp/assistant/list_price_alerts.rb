# frozen_string_literal: true

module Assistant
  class ListPriceAlerts < Tool
    include AlertLimit

    MOST = 100

    tool_name "list_price_alerts"
    title "Read the price alerts"
    description "The user's price alerts: those that wait for a price, are paused, or have been reached."
    takes
    annotations(**READS)

    def answer
      alerts = user.price_alerts.includes(:asset).newest_first
      total = alerts.count
      { total: total, note: note_beyond(MOST, total),
        active_alerts: active_alerts,
        alerts: alerts.first(MOST).map { |alert| row(alert) } }.compact
    end

    private

    def row(alert)
      AlertFacts.of(alert).merge(
        status: alert.status, paused_because: AlertFacts.why_paused(alert), set_on: alert.created_at.to_date,
        reached_on: alert.reached_on, reached_price: AssetFacts.figure(alert.reached_price)
      ).compact
    end
  end
end
