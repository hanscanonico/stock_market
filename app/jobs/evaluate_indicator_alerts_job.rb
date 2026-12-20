# frozen_string_literal: true

class EvaluateIndicatorAlertsJob < ApplicationJob
  queue_as :notifications

  def perform
    triggers_by_user = Hash.new { |h, k| h[k] = [] }

    answers.each do |(alert, _asset), answer|
      # claim_trigger! re-checks under a row lock, so overlapping runs can't double-notify.
      next unless answer.holds? && alert.claim_trigger!(answer)

      triggers_by_user[alert.user_id] << { alert: alert, value: answer.value }
    end

    triggers_by_user.each_value do |triggered_alerts|
      user = triggered_alerts.first[:alert].user
      IndicatorAlertMailer.triggered(user, triggered_alerts).deliver_later
    end
  end

  private

  def answers
    alerts = IndicatorAlert.active.includes(:user, :asset).reject(&:in_cooldown?)
    Indicators::ConditionEvaluationService.answers(alerts.map { |alert| [alert, alert.asset] })
  end
end
