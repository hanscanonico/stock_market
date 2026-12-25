# frozen_string_literal: true

module ConditionChartsHelper
  # [[role, name]]
  def condition_chart_names(chart, pane)
    names = pane.lines.map { |line| [line.role, condition_chart_name(line.spec)] }
    pane.level ? names.push([:compared, alert_number(chart.threshold)]) : names
  end

  # The lowest and the highest value drawn: a pane has no other scale.
  def condition_chart_extremes(chart, pane)
    low, high = pane.extremes.map do |value|
      pane.priced? ? instrument_price(chart.asset, value) : alert_number(value, significant: true)
    end
    t("alert_values.chart.extremes", low: low, high: high)
  end

  # Of each close: % across the chart, and what to read there.
  def condition_chart_readings(chart)
    chart.days.map { |day| [day.across, 0, condition_chart_reading(chart.asset, day)] }
  end

  private

  def condition_chart_name(spec) = alert_series_label(spec.kind, spec.period, spec.output)

  def condition_chart_reading(asset, day)
    sides = day.sides.compact.map do |spec, value|
      "#{condition_chart_name(spec)} #{alert_number(alert_reading(value))}"
    end
    met = t("alert_values.chart.met") if day.met
    [l(day.date, format: :session), instrument_price(asset, day.close), *sides, met].compact.join(" · ")
  end
end
