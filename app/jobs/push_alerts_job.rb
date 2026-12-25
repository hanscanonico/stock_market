# frozen_string_literal: true

class PushAlertsJob < PushNewsJob
  queue_as :notifications

  private

  def message(user, alert_ids, kind:, prices: [])
    alerts = user.public_send("#{kind}_alerts").gone_off.where(id: alert_ids).includes(:asset).order(:id).to_a
    kind == "price" ? AlertNotification.of_prices(alerts) : AlertNotification.of_indicators(alerts, prices: prices)
  end
end
