# frozen_string_literal: true

# Tells a user's devices about the alerts that just went off, beside the email (ADR 0033).
class PushAlertsJob < ApplicationJob
  queue_as :notifications

  def perform(user, alert_ids, kind:, prices: [])
    devices = user.push_subscriptions.reachable.to_a
    return if devices.empty?

    message = I18n.with_locale(user.locale) { message(user, alert_ids, kind, prices) }
    ActiveJob.perform_all_later(devices.map { |device| PushNotificationJob.new(device, message) }) if message
  end

  private

  def message(user, alert_ids, kind, prices)
    alerts = user.public_send("#{kind}_alerts").where(id: alert_ids).includes(:asset).order(:id).to_a
    kind == "price" ? AlertNotification.of_prices(alerts) : AlertNotification.of_indicators(alerts, prices: prices)
  end
end
