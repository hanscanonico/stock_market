# frozen_string_literal: true

module IndicatorLoading
  extend ActiveSupport::Concern

  private

  def indicator_selection(config)
    return parameterless_indicator_selection(config) if config.period_free?

    requested = Array(show_params["#{config.kind}_periods"]).map(&:to_i).select(&:positive?)
    { periods: config.periods & requested, resolved_params: {} }
  end

  def parameterless_indicator_selection(config)
    return { periods: [], resolved_params: {} } unless show_params["#{config.kind}_enabled"] == "1"

    { periods: nil, resolved_params: config.resolve_params(show_params["#{config.kind}_params"]) }
  end
end
