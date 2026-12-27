# frozen_string_literal: true

module BelowHighHelper
  # +high+ picks the texts: the "record" of a stock, or the last "high" of an index.
  def below_high_words(chart, name:, high:)
    texts = "below_high.#{high}"
    { title: t("#{texts}.title"),
      keys: [t("#{texts}.threshold", fall: article_percent(-chart.threshold, signed: false, precision: 0))],
      label: t("#{texts}.label", name: name, **below_high_point(chart.deepest)),
      readings: chart.readings.map { |point| [point.across, point.down, below_high_reading(texts, point)] } }
  end

  private

  def below_high_reading(texts, point)
    t("#{texts}.#{point.fall.zero? ? :at : :below}", **below_high_point(point))
  end

  def below_high_point(point)
    { date: l(point.date, format: :session), fall: article_gap(point.fall.abs, signed: false) }
  end
end
