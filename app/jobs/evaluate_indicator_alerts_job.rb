# frozen_string_literal: true

class EvaluateIndicatorAlertsJob < ApplicationJob
  queue_as :default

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
    return if within_cooldown?(alert)

    result = Indicators::AlertEvaluatorService.call(
      alert: alert,
      asset_values: asset_values,
      warmup_values: []
    )
    return unless result[:triggered]

    alert.update!(
      last_triggered_at: Time.current,
      last_value: result[:value],
      active: alert.repeat
    )
    triggers_by_user[alert.user_id] << { alert: alert, value: result[:value] }
  rescue StandardError => e
    Rails.logger.error("IndicatorAlert##{alert.id} evaluation failed: #{e.message}")
  end

  def active_alerts_by_asset
    IndicatorAlert.active.includes(:user, :asset).group_by(&:asset_id)
  end

  def load_values(asset_id)
    # .last(n) on an asc-ordered relation returns the final n rows, still in asc order
    Assets::Value
      .where(asset_id: asset_id)
      .order(date: :asc)
      .last(ROWS_PER_ASSET)
  end

  def within_cooldown?(alert)
    return false unless alert.last_triggered_at

    hours_since = (Time.current - alert.last_triggered_at) / 3600.0
    hours_since < alert.cooldown_hours
  end
end
