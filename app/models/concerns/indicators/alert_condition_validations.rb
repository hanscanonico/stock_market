# frozen_string_literal: true

module Indicators
  module AlertConditionValidations
    extend ActiveSupport::Concern

    included do
      # A form sends the side that its condition doesn't use, blank.
      normalizes :output, :compare_kind, :compare_output, with: ->(name) { name.presence }

      before_validation :auto_set_single_output

      validates :indicator_kind, presence: true
      validate :indicator_kind_is_alertable
      validates :output, presence: true
      validate :output_valid_for_kind
      validate :period_valid_for_kind
      validates :comparator, presence: true
      validate :compare_kind_is_alertable
      validate :compare_output_valid_for_kind
      validate :compare_period_valid_for_kind
      validate :periods_fit_their_columns
      validate :exactly_one_right_branch
      validates :threshold, numericality: true, allow_nil: true
      validate :threshold_fits_column if self < ApplicationRecord
    end

    private

    def auto_set_single_output
      return if output.present?

      config = IndicatorConfig::REGISTRY[indicator_kind&.to_sym]
      return unless config&.alert_outputs&.size == 1

      self.output = config.alert_outputs.keys.first
    end

    def indicator_kind_is_alertable
      return if indicator_kind.blank? || IndicatorConfig::REGISTRY.key?(indicator_kind.to_sym)

      errors.add(:indicator_kind, :not_alertable)
    end

    # The forms offer metrics only once an indicator is chosen.
    def output_valid_for_kind
      return errors.delete(:output) if indicator_kind.blank?
      return if output.blank?

      config = IndicatorConfig::REGISTRY[indicator_kind&.to_sym]
      return unless config

      errors.add(:output, :invalid) unless config.alert_outputs.key?(output)
    end

    def period_valid_for_kind
      config = IndicatorConfig::REGISTRY[indicator_kind&.to_sym]
      return unless config&.takes_period?

      check_period(:period, config)
    end

    def compare_kind_is_alertable
      return if compare_kind.blank?
      return if compare_kind == "price"
      return if IndicatorConfig::REGISTRY.key?(compare_kind.to_sym)

      errors.add(:compare_kind, :not_alertable)
    end

    def compare_output_valid_for_kind
      return unless compare_kind.present? && compare_kind != "price"

      config = IndicatorConfig::REGISTRY[compare_kind.to_sym]
      return unless config

      errors.add(:compare_output, :invalid) unless config.alert_outputs.key?(compare_output.to_s)
    end

    def compare_period_valid_for_kind
      return if compare_kind.blank?

      config = IndicatorConfig::REGISTRY[compare_kind.to_sym]
      return unless config&.takes_period?

      check_period(:compare_period, config)
    end

    def check_period(attribute, config)
      periods = config.workable_periods
      return if periods.cover?(public_send(attribute))

      errors.add(attribute, :period_out_of_range, min: periods.min, max: periods.max)
    end

    # Only an indicator that takes a period has its range checked, but one sent for another, or for the price, is
    # stored all the same.
    def periods_fit_their_columns
      %i[period compare_period].each do |attribute|
        next if errors.include?(attribute)
        next if self.class.type_for_attribute(attribute).serializable?(public_send(attribute))

        errors.add(attribute, :invalid)
      end
    end

    def threshold_fits_column
      return if threshold.nil? || errors.include?(:threshold) || self.class.fits_numeric_column?(:threshold, threshold)

      errors.add(:threshold, :invalid)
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
  end
end
