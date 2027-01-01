# frozen_string_literal: true

module RateDecisionsHelper
  # The Fed sets a range of rates, given by its top and its width. The ECB sets a single rate.
  def rate_decision_text(decision, range_width)
    return t("rate_decisions.unknown") if decision.kind.nil?

    t("rate_decisions.decided.#{decision.kind}", rate: rate_text(decision.rate, range_width))
  end

  # A narrow column may break a range after its dash, with an empty +joiner+.
  def rate_text(rate, range_width, joiner: "\u2060")
    text = article_percent(rate, signed: false, precision: 2)
    range_width ? "#{article_number(rate - range_width)}–#{joiner}#{text}" : text
  end

  def rate_decisions_chart_words(chart, page)
    meetings = chart.values.keys
    { title: t("rate_decisions.chart.title", index: page.index_name),
      label: t("rate_decisions.chart.label", index: page.index_name),
      rows: meetings.map { rate_decision_reading(it, page.range_width) },
      short_names: first_of_each_year(meetings.map(&:date)) }
  end

  # Averages here are a few hundredths of a percent, which one decimal would hide.
  def rate_day_change(value, **) = article_percent(value&.round(2), precision: 2, **)

  private

  def rate_decision_reading(meeting, range_width)
    [l(meeting.date, format: :session), rate_decision_text(meeting.decision, range_width), rate_day_change(meeting.day)]
  end
end
