# frozen_string_literal: true

class EvaluateIndicatorAlertsJob < ApplicationJob
  queue_as :notifications

  def perform
    alerts = IndicatorAlert.active.where(asset: Asset.recently_priced).includes(:user, :asset)
    IndicatorAlerts::FireService.call(alerts).group_by(&:user).each do |user, fired|
      IndicatorAlertMailer.triggered(user, fired.map(&:id)).deliver_later
    end
  end
end
