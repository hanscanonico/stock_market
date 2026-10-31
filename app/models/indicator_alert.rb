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

  # Re-checks state under the row lock; false means a concurrent run already claimed or deactivated
  # the alert, so callers notify only once.
  def claim_trigger!(value)
    with_lock do
      if active? && !in_cooldown?
        now = Time.current
        # update_columns: firing must not be blocked by condition validations (e.g. a removed period).
        update_columns(last_triggered_at: now, last_value: value, active: repeat, updated_at: now)
        true
      else
        false
      end
    end
  end

  private

  def below_alert_quota
    return if user.nil?
    return if user.pro?
    return if user.indicator_alerts.active.count < FREE_ALERT_LIMIT

    errors.add(:base, :alert_quota_exceeded, limit: FREE_ALERT_LIMIT)
  end
end
