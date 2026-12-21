# frozen_string_literal: true

class EvaluateIndicatorAlertsJob < ApplicationJob
  queue_as :notifications

  def perform
    triggers_by_user = Hash.new { |h, k| h[k] = [] }

    answers.each do |(alert, _asset), answer|
      next unless answer.holds? && claim(alert, answer)

      triggers_by_user[alert.user_id] << { alert: alert, value: answer.value }
    end

    triggers_by_user.each_value do |triggered_alerts|
      user = triggered_alerts.first[:alert].user
      IndicatorAlertMailer.triggered(user, triggered_alerts).deliver_later
    end
  end

  private

  # claim_trigger! re-checks under a row lock, so overlapping runs can't double-notify.
  def claim(alert, answer)
    alert.claim_trigger!(answer)
  rescue StandardError => e
    Rails.logger.error("EvaluateIndicatorAlertsJob: IndicatorAlert##{alert.id} failed: #{e.message}")
    Sentry.capture_exception(e, extra: { indicator_alert_id: alert.id }) if Sentry.initialized?
    false
  end

  def answers
    alerts = IndicatorAlert.active.includes(:user, :asset).reject(&:in_cooldown?)
    Indicators::ConditionEvaluationService.answers(alerts.map { |alert| [alert, alert.asset] })
  end
end
