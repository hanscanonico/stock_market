# frozen_string_literal: true

class EvaluateIndicatorAlertsJob < ApplicationJob
  queue_as :notifications

  def perform
    alerts = IndicatorAlert.able_to_go_off.where(asset: Asset.recently_priced).includes(:user, :asset)
    IndicatorAlerts::FireService.call(alerts).group_by(&:user).each { |user, fired| announce(user, fired.map(&:id)) }
  end

  private

  def announce(user, alert_ids)
    IndicatorAlertMailer.triggered(user, alert_ids).deliver_later
    PushAlertsJob.perform_later(user, alert_ids, kind: "indicator")
  end
end
