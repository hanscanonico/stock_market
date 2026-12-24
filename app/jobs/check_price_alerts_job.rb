# frozen_string_literal: true

class CheckPriceAlertsJob < ApplicationJob
  queue_as :quotes

  def perform
    PriceAlerts::CheckService.call.group_by(&:user).each do |user, alerts|
      PriceAlertMailer.reached(user, alerts).deliver_later
    end
  end
end
