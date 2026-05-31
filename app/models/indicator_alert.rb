# frozen_string_literal: true

class IndicatorAlert < ApplicationRecord
  COMPARATORS = %w[crosses_above crosses_below is_above is_below].freeze
  FREE_ALERT_LIMIT = 1

  belongs_to :user
  belongs_to :asset

  enum :comparator, COMPARATORS.index_with { |c| c }, prefix: false

  scope :active, -> { where(active: true) }

  before_validation :auto_set_single_output

  validates :indicator_kind, presence: true
  validates :output, presence: true
  validates :comparator, presence: true, inclusion: { in: COMPARATORS }
  validate :indicator_kind_is_alertable
  validate :output_valid_for_kind
  validate :compare_kind_is_alertable
  validate :compare_output_valid_for_kind
  validate :exactly_one_right_branch
  validate :below_alert_quota, on: :create

  validates :cooldown_hours, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 720 }

  private

  def auto_set_single_output
    return if output.present?

    config = IndicatorConfig::REGISTRY[indicator_kind&.to_sym]
    return unless config&.alert_metrics&.size == 1

    self.output = config.alert_metrics.keys.first
  end

  def compare_kind_is_alertable
    return if compare_kind.blank?
    return if compare_kind == "price"

    config = IndicatorConfig::REGISTRY[compare_kind.to_sym]
    errors.add(:compare_kind, :not_alertable) if config&.alert_metrics.blank?
  end

  def compare_output_valid_for_kind
    return unless compare_kind.present? && compare_kind != "price"

    config = IndicatorConfig::REGISTRY[compare_kind.to_sym]
    return unless config&.alert_metrics

    errors.add(:compare_output, :invalid) unless config.alert_metrics.key?(compare_output.to_s)
  end

  def indicator_kind_is_alertable
    config = IndicatorConfig::REGISTRY[indicator_kind&.to_sym]
    return if config&.alert_metrics.present?

    errors.add(:indicator_kind, :not_alertable)
  end

  def output_valid_for_kind
    config = IndicatorConfig::REGISTRY[indicator_kind&.to_sym]
    return unless config&.alert_metrics

    errors.add(:output, :invalid) unless config.alert_metrics.key?(output)
  end

  def exactly_one_right_branch
    has_threshold = threshold.present?
    has_compare   = compare_kind.present?

    if has_threshold && has_compare
      errors.add(:base, :ambiguous_right_branch)
    elsif !has_threshold && !has_compare
      errors.add(:base, :missing_right_branch)
    end
  end

  def below_alert_quota
    return if user.nil?
    return if user.pro?
    return if user.indicator_alerts.active.count < FREE_ALERT_LIMIT

    errors.add(:base, :alert_quota_exceeded, limit: FREE_ALERT_LIMIT)
  end
end
