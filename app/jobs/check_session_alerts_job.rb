# frozen_string_literal: true

class CheckSessionAlertsJob < ApplicationJob
  queue_as :quotes
  limits_concurrency key: "session_alerts", duration: 5.minutes

  def perform
    IndicatorAlerts::SessionCheckService.call.group_by { |alert, _live| alert.user }.each do |user, fired|
      prices = fired.uniq { |alert, _live| alert.asset_id }.map do |alert, live|
        { asset_id: alert.asset_id, price: live.price, at: live.local_time }
      end
      IndicatorAlertMailer.triggered(user, fired.map(&:first), prices).deliver_later
    end
  end
end
