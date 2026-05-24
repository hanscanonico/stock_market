# frozen_string_literal: true

class UserChartPreference < ApplicationRecord
  belongs_to :user
  belongs_to :asset, optional: true

  validate :enabled_indicators_format

  private

  def enabled_indicators_format
    return if enabled_indicators.nil? # nil is fine; DB default is []
    return if enabled_indicators.is_a?(Array) &&
              enabled_indicators.all? { |e| valid_entry?(e) }

    errors.add(:enabled_indicators, :invalid)
  end

  def valid_entry?(entry)
    return false unless entry.is_a?(Hash)
    return false unless entry["kind"].present? && IndicatorConfig::REGISTRY.key?(entry["kind"].to_sym)
    return false unless entry["position"].is_a?(Integer)
    return false unless entry.fetch("params", {}).is_a?(Hash)

    true
  end
end
