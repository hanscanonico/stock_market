# frozen_string_literal: true

module JanuaryBarometersHelper
  def january_latest_text(index)
    parts = index.known_signs.map do |sign|
      t("january_barometers.latest.#{sign}.known", change: article_percent(index.latest.public_send(sign).change))
    end
    t("january_barometers.latest.year", year: index.latest.year, signs: parts.join(", ")) if parts.any?
  end

  def first_sessions_so_far_text(period, so_far)
    from, to = [period.first_day, period.last_day].map { |day| l(day, format: :session) }
    t("january_barometers.start_so_far_html", year: period.last_day.year, from: from, to: to, **so_far_texts(so_far))
  end

  def january_chart_words(index, chart)
    { title: t("january_barometers.chart.title"), label: t("january_barometers.chart.label", name: index.name),
      series: %w[rest january].map { t("january_barometers.columns.#{it}") },
      rows: chart.values.map { |year, figures| [year, *figures.map { article_percent(it) }] },
      short_names: end_names(chart.values, *%w[best worst].map { t("january_barometers.chart.#{it}") }) }
  end

  def january_answer_text(index)
    shares = index.record(:january).to_h.transform_values { |summary| whole_percent(summary.rise_share) }
    t("january_barometers.answer", name: index.name, **shares)
  end
end
