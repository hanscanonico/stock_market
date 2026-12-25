# frozen_string_literal: true

module IndicatorAlertsHelper
  # A comparison with the price is stored with the price on the right, but reads better the other way round.
  def alert_condition_summary(alert)
    left = alert_left_label(alert)
    comparator = alert.comparator
    right = if alert.threshold.present?
              alert_number(alert.threshold)
            else
              alert_series_label(alert.compare_kind, alert.compare_period, alert.compare_output)
            end
    left, comparator, right = right, Indicators::Comparator.mirrored(comparator), left if alert.compare_kind == "price"
    "#{left} #{t("alerts.comparators.#{comparator}")} #{right}"
  end

  # All the price alerts are on the page, so only the indicator alerts of its page are named.
  def live_alerts_attributes(alerts, list)
    options = { symbols: list.symbols.join(","), alerts: alerts.map(&:id).join(",").presence }
    live_list_attributes(list, url: live_alerts_path(options.compact))
  end

  def alert_fields_beside_the_condition
    %w[authenticity_token _method] + %w[during_session repeat cooldown_hours].map { "indicator_alert[#{it}]" }
  end

  def live_alert_preview_attributes(preview)
    condition = preview.alert.condition.merge(asset_id: preview.alert.asset_id, alert_id: preview.saved&.id)
    live_list_attributes(preview.list, url: live_alert_preview_path(condition.compact_blank))
  end

  # Ends as the refresh of a list looks for it, and stays the alert's own.
  def alert_live_id(alert, figure) = "#{dom_id(alert)}_#{dom_id(alert.asset, figure)}"

  def alert_left_label(alert)
    alert_series_label(alert.indicator_kind, alert.period, alert.output)
  end

  # Names the value an email gives, as the condition may start with the price instead.
  def alert_measure(alert, value)
    t("alerts.measure", name: alert_left_label(alert), value: alert_number(value))
  end

  def alert_email_subject(email)
    first = email.items.first
    t("indicator_alert_mailer.triggered.subject", count: email.count, symbols: email.symbols,
                                                  condition: alert_condition_summary(first.alert))
  end

  def alert_number(value)
    number_with_precision(value, precision: 4, strip_insignificant_zeros: true,
                                 separator: t("articles.data.format.separator"),
                                 delimiter: t("articles.data.format.delimiter"))
  end

  def alert_current_values(line)
    return t("alert_values.no_prices") if line.bar_date.nil?

    sides = line.sides.map { |side| alert_side(side) }
    t("alert_values.line", date: l(line.bar_date, format: :session), sides: sides.join(", "))
  end

  # Of a price that is not a close yet. Nothing for an alert that needs more than a price.
  def alert_values_now(line)
    t("alert_values.now", sides: sides_beside_the_price(line)) if line
  end

  # A crossing lasts a day, a level any number of them.
  def alert_past_year(past_year, crosses:)
    since, last = [past_year.since, past_year.dates.last].map { |date| date && l(date, format: :session) }
    closes = since ? t("alert_values.preview.since", date: since) : t("alert_values.preview.year")
    t("alert_values.preview.#{crosses ? :times : :days}", closes: closes, count: past_year.dates.size,
                                                          total: past_year.days, date: last)
  end

  def alert_preview_state(preview) = (t("alert_values.preview.holds") if preview.holds_already?)

  # The day an alert went off, or the price if that was during the session.
  def fired_alert_values(item)
    return alert_current_values(item.values) if item.price.nil?

    t("alert_values.session.line", price: instrument_price(item.asset, item.price[:price]),
                                   time: live_quote_time(item.price[:at]),
                                   sides: sides_beside_the_price(item.values))
  end

  # Only a condition we could save: the address of the form can hold anything.
  def alert_filled_in?(alert)
    condition = ScreenerCriteria.new(alert.attributes.slice(*ScreenerCriteria.attribute_names))
    alert.errors.empty? && condition.valid? &&
      (condition.threshold.nil? || IndicatorAlert.fits_numeric_column?(:threshold, condition.threshold))
  end

  def alert_series_label(kind, period, output)
    return t("alerts.series.price") if kind.to_s == "price"

    config = IndicatorConfig::REGISTRY[kind&.to_sym]
    return kind.to_s unless config

    name = alert_output_name(config, output)
    days = "(#{period})" if period.present? && config.takes_period?
    # "MACD line", not "MACD MACD line".
    (name&.include?(config.abbr) ? [name, days] : [config.abbr, days, name]).compact.join(" ")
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
      [config.kind.to_s, { periods: config.selectable_periods, outputs: outputs,
                           default_period: config.default_period, max_period: config.workable_periods&.max,
                           reads_days_in_progress: config.reads_days_in_progress?, needs_range: config.needs_range? }]
    end
    registry.to_json
  end

  private

  # Four decimals tell an RSI of 29.9991 from the 30 it fell below; they are noise on a price in thousands.
  def alert_reading(value) = value&.abs.to_f >= 1000 ? value.round(2) : value

  # Only where an indicator draws several lines.
  def alert_output_name(config, output)
    t(config.outputs[output.to_s]) if config.outputs.size > 1 && config.outputs.key?(output.to_s)
  end

  def sides_beside_the_price(line)
    line.sides.reject { |side| side.kind == "price" }.map { |side| alert_side(side) }.join(", ")
  end

  def alert_side(side)
    name = alert_series_label(side.kind, side.period, side.output)
    return t("alert_values.missing", name: name) if side.value.nil?

    t("alert_values.side", name: name, value: alert_number(alert_reading(side.value)))
  end
end
