# frozen_string_literal: true

module IndicatorAlerts
  # Returns the alerts that have just gone off. +newest+ is that of Indicators::ConditionEvaluationService.
  class FireService
    include Callable

    def initialize(alerts, newest: {})
      @alerts = alerts.reject(&:in_cooldown?)
      @newest = newest
    end

    def call
      pairs = @alerts.map { |alert| [alert, alert.asset] }
      answers = Indicators::ConditionEvaluationService.answers(pairs, newest: @newest)
      answers.filter_map { |(alert, _asset), answer| alert if answer.holds? && claim(alert, answer) }
    end

    private

    # claim_trigger! re-checks under a row lock, so overlapping runs can't double-notify.
    def claim(alert, answer)
      alert.claim_trigger!(answer)
    rescue StandardError => e
      Rails.logger.error("IndicatorAlerts::FireService: IndicatorAlert##{alert.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { indicator_alert_id: alert.id }) if Sentry.initialized?
      false
    end
  end
end
