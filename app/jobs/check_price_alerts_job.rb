# frozen_string_literal: true

class CheckPriceAlertsJob < ApplicationJob
  queue_as :quotes
  limits_concurrency key: "price_alerts", duration: 5.minutes

  def perform
    PriceAlerts::CheckService.call
    PriceAlert.to_announce.includes(:user).group_by(&:user).each { |user, alerts| announce(user, alerts) }
  end

  private

  # Marked afterwards: a run that dies in between sends the news twice rather than never.
  def announce(user, alerts)
    PriceAlertMailer.reached(user, alerts.map(&:id)).deliver_later
    PushAlertsJob.perform_later(user, alerts.map(&:id), kind: "price")
    alerts.each { |alert| alert.update_columns(notified_at: Time.current) }
  end
end
