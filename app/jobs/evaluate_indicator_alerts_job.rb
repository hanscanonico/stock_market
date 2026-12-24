# frozen_string_literal: true

class EvaluateIndicatorAlertsJob < ApplicationJob
  queue_as :notifications

  def perform
    fired = answers.filter_map { |(alert, _asset), answer| alert if answer.holds? && claim(alert, answer) }

    fired.group_by(&:user).each { |user, alerts| IndicatorAlertMailer.triggered(user, alerts).deliver_later }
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
    alerts = IndicatorAlert.active.where(asset: Asset.recently_priced)
                           .includes(:user, :asset).reject(&:in_cooldown?)
    Indicators::ConditionEvaluationService.answers(alerts.map { |alert| [alert, alert.asset] })
  end
end
