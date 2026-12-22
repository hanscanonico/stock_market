# frozen_string_literal: true

module IndicatorAlertsHelper
  def alert_condition_summary(alert)
    left_label  = alert_series_label(alert.indicator_kind, alert.period, alert.output)
    comparator  = t("alerts.comparators.#{alert.comparator}")
    right_label = if alert.threshold.present?
                    number_with_precision(alert.threshold, precision: 4, strip_insignificant_zeros: true)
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
    parts << t(config.outputs[output.to_s]) if config.outputs.key?(output.to_s) && config.outputs.size > 1
    parts.join(" ")
  end

  def alert_right_operand_type(compare_kind, chosen: nil)
    return chosen if chosen.in?(%w[threshold series])

    compare_kind.present? ? "series" : "threshold"
  end

  def alert_comparator_options
    IndicatorAlert::COMPARATORS.map { |comparator| [t("alerts.comparators.#{comparator}"), comparator] }
  end

  def alert_indicator_options(alertable_configs, include_price: false)
    groups = alertable_configs.group_by(&:group).map do |group, configs|
      [t("indicator_groups.#{group}"), configs.map { |c| [t("#{c.i18n_namespace}.title"), c.kind.to_s] }]
    end
    groups.unshift([t("alerts.series.price"), [[t("alerts.series.price"), "price"]]]) if include_price
    groups
  end

  def alert_registry_json(alertable_configs)
    registry = alertable_configs.to_h do |config|
      outputs = config.alert_outputs.map { |key, i18n_key| [t(i18n_key), key] }
      [config.kind.to_s, { periods: config.selectable_periods, outputs: outputs }]
    end
    registry.to_json
  end
end
