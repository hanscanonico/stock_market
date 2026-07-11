# frozen_string_literal: true

class IndicatorAlert < ApplicationRecord
  include Indicators::AlertConditionValidations
  include Indicators::AlertCondition

  COMPARATORS = Indicators::Comparator.names.freeze
  FREE_ALERT_LIMIT = 1

  belongs_to :user
  belongs_to :asset

  enum :comparator, COMPARATORS.index_with { |c| c }, prefix: false

  scope :active, -> { where(active: true) }

  validates :indicator_kind, presence: true
  validates :output, presence: true
  validates :comparator, presence: true, inclusion: { in: COMPARATORS }
  validate :below_alert_quota, on: :create

  validates :cooldown_hours, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 720 }

  def in_cooldown?
    return false unless last_triggered_at

    last_triggered_at > cooldown_hours.hours.ago
  end

  # Bookkeeping when the alert fires; one-shot alerts (repeat: false)
  # deactivate themselves.
  def record_trigger!(value)
    update!(last_triggered_at: Time.current, last_value: value, active: repeat)
  end

  private

  def below_alert_quota
    return if user.nil?
    return if user.pro?
    return if user.indicator_alerts.active.count < FREE_ALERT_LIMIT

    errors.add(:base, :alert_quota_exceeded, limit: FREE_ALERT_LIMIT)
  end
end
