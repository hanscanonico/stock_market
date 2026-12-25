# frozen_string_literal: true

class CheckSessionAlertsJob < ApplicationJob
  queue_as :quotes
  limits_concurrency key: "session_alerts", duration: 5.minutes

  def perform
    IndicatorAlerts::SessionCheckService.call.group_by { |alert, _live| alert.user }.each do |user, fired|
      prices = fired.uniq { |alert, _live| alert.asset_id }.map do |alert, live|
        low, high = live.low_and_high
        { asset_id: alert.asset_id, price: live.price, low: low, high: high, at: live.local_time,
          close_before: live.close_before }.compact
      end
      announce(user, fired.map { |alert, _live| alert.id }, prices)
    end
  end

  private

  def announce(user, alert_ids, prices)
    IndicatorAlertMailer.triggered(user, alert_ids, prices).deliver_later
    PushAlertsJob.perform_later(user, alert_ids, kind: "indicator", prices: prices)
  end
end
