# frozen_string_literal: true

class CheckPriceAlertsJob < ApplicationJob
  queue_as :quotes
  limits_concurrency key: "price_alerts", duration: 5.minutes

  def perform
    PriceAlerts::CheckService.call
    PriceAlert.to_announce.includes(:user).group_by(&:user).each { |user, alerts| announce(user, alerts) }
  end

  private

  # Marked afterwards: a run that dies in between sends the email twice rather than never.
  def announce(user, alerts)
    PriceAlertMailer.reached(user, alerts.map(&:id)).deliver_later
    alerts.each { |alert| alert.update_columns(notified_at: Time.current) }
  end
end
