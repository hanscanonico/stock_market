# frozen_string_literal: true

module ChartPreferenceLoading
  extend ActiveSupport::Concern

  private

  def build_active_indicator_entries(asset)
    if current_user
      preference_based_entries(asset)
    else
      url_param_based_entries
    end
  end

  # Hidden panes go last so a pane the picker adds shows where it is saved, at the end. Guests'
  # indicators come from URL params, which carry no order, so their panes keep the registry order.
  def build_pane_configs(entries)
    paned = IndicatorConfig::REGISTRY.values.select(&:paned?)
    current_user ? (entries.pluck(:config) & paned) | paned : paned
  end

  def preference_based_entries(asset)
    preference = current_user.chart_preference_for(asset)
    return url_param_based_entries if preference.nil?

    entries = preference.enabled_indicators
    saved = entries.sort_by { |e| e["position"].to_i }.filter_map do |e|
      config = IndicatorConfig::REGISTRY[e["kind"].to_sym]
      config ? { config: config, saved_params: e.fetch("params", {}) } : nil
    end
    url_extras = url_param_based_entries.reject do |url_e|
      saved.any? { |s| s[:config].kind == url_e[:config].kind }
    end
    saved + url_extras
  end

  def url_param_based_entries
    IndicatorConfig::REGISTRY.values.filter_map do |config|
      params_for_config = extract_url_params(config)
      params_for_config && { config: config, saved_params: params_for_config }
    end
  end

  def extract_url_params(config)
    if config.period_free?
      return nil unless show_params["#{config.kind}_enabled"] == "1"

      config.params.transform_keys(&:to_s).transform_values(&:to_s)
    else
      periods = Array(show_params["#{config.kind}_periods"])
      return nil unless periods.any?

      { "periods" => periods.map(&:to_i) }
    end
  end
end
