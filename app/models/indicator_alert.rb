# frozen_string_literal: true

class IndicatorAlert < ApplicationRecord
  include Indicators::AlertConditionValidations

  COMPARATORS = %w[crosses_above crosses_below is_above is_below].freeze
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

  # Crossing comparators need the previous values of both series; level
  # comparators (is_above/is_below) only the current ones.
  def crosses?
    comparator.start_with?("crosses_")
  end

  def condition_met?(curr_left:, curr_right:, prev_left: nil, prev_right: nil)
    case comparator
    when "crosses_above"
      (prev_left - prev_right) <= 0 && (curr_left - curr_right).positive?
    when "crosses_below"
      (prev_left - prev_right) >= 0 && (curr_left - curr_right).negative?
    when "is_above"
      curr_left > curr_right
    when "is_below"
      curr_left < curr_right
    else
      false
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
