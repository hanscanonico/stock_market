# frozen_string_literal: true

module ArticleChartsHelper
  def yearly_returns_summary(result)
    t("articles.data.calendar_returns.summary",
      positive: result.positive_count, total: result.full_years.size,
      best_year: result.best.year, best: article_percent(result.best.change),
      worst_year: result.worst.year, worst: article_percent(result.worst.change))
  end

  def article_years_chart_words(result)
    years = result.chart.values
    { title: t("articles.data.calendar_returns.chart.title"),
      label: t("articles.data.calendar_returns.chart.label", name: result.series.name),
      rows: years.map { |row, (change)| [article_year_label(row), article_percent(change)] },
      short_names: year_names(years.keys.map(&:year)) }
  end

  # A column for the first of two series, and a mark across it for the second. +years+ are named as in the table.
  def article_two_series_words(chart, label:, series:, years: chart.values.keys)
    { title: t("articles.data.calendar_returns.chart.title"), label: label, series: series,
      rows: years.zip(chart.values.values).map { |year, changes| [year, *changes.map { article_percent(it) }] },
      short_names: year_names(chart.values.keys) }
  end
end
