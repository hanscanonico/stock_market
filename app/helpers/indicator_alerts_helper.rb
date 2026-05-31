# frozen_string_literal: true

module IndicatorAlertsHelper
  def alert_condition_summary(alert)
    left_label  = alert_series_label(alert.indicator_kind, alert.period, alert.output)
    comparator  = t("alerts.comparators.#{alert.comparator}")
    right_label = if alert.threshold.present?
                    alert.threshold.to_f.round(4).to_s
                  else
                    alert_series_label(alert.compare_kind, alert.compare_period, alert.compare_output)
                  end
    "#{left_label} #{comparator} #{right_label}"
  end

  def alert_series_label(kind, period, output)
    return t("alerts.series.price") if kind.to_s == "price"

    config = IndicatorConfig::REGISTRY[kind&.to_sym]
    return kind.to_s unless config

    parts = [config.abbr]
    parts << "(#{period})" if period.present?
    if config.alert_metrics&.key?(output.to_s) && config.alert_metrics.size > 1
      parts << t(config.alert_metrics[output.to_s])
    end
    parts.join(" ")
  end

  def alert_indicator_options(alertable_configs, include_price: false)
    options = alertable_configs.map { |c| [c.abbr, c.kind.to_s] }
    options.unshift([t("alerts.series.price"), "price"]) if include_price
    options
  end

  def alert_registry_json(alertable_configs)
    registry = {}
    alertable_configs.each do |config|
      calc_params = config.calculator.instance_method(:initialize).parameters.map(&:last)
      periods = if calc_params.include?(:period)
                  (config.pro_periods || config.free_periods || []).uniq.sort
                else
                  []
                end
      outputs = config.alert_metrics.map { |key, i18n_key| [t(i18n_key), key] }
      registry[config.kind.to_s] = { periods: periods, outputs: outputs }
    end
    registry.to_json
  end
end
