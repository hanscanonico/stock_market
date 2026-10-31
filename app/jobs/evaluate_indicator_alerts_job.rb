# frozen_string_literal: true

class EvaluateIndicatorAlertsJob < ApplicationJob
  queue_as :notifications

  ROWS_PER_ASSET = 500

  def perform
    triggers_by_user = Hash.new { |h, k| h[k] = [] }

    active_alerts_by_asset.each do |asset_id, alerts|
      asset_values = load_values(asset_id)
      next if asset_values.size < 2

      alerts.each do |alert|
        evaluate_alert(alert, asset_values, triggers_by_user)
      end
    end

    triggers_by_user.each_value do |triggered_alerts|
      user = triggered_alerts.first[:alert].user
      IndicatorAlertMailer.triggered(user, triggered_alerts).deliver_later
    end
  end

  private

  def evaluate_alert(alert, asset_values, triggers_by_user)
    # Cheap pre-check on the data loaded at job start; claim_trigger! below
    # re-checks under a row lock so overlapping runs can't double-notify.
    return if alert.in_cooldown?

    result = Indicators::AlertEvaluatorService.call(
      alert: alert,
      asset_values: asset_values,
      warmup_values: []
    )
    return unless result[:triggered]
    return unless alert.claim_trigger!(result[:value])

    triggers_by_user[alert.user_id] << { alert: alert, value: result[:value] }
  rescue StandardError => e
    Rails.logger.error("IndicatorAlert##{alert.id} evaluation failed: #{e.message}")
    return unless Sentry.initialized?

    Sentry.capture_exception(e, extra: { indicator_alert_id: alert.id, asset_id: alert.asset_id })
  end

  def active_alerts_by_asset
    IndicatorAlert.active.includes(:user, :asset).group_by(&:asset_id)
  end

  def load_values(asset_id)
    Assets::Value.where(asset_id: asset_id).trailing(ROWS_PER_ASSET)
  end
end
