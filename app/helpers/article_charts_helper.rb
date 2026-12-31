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

  def article_lump_sum_chart_words(result)
    { title: t("articles.data.lump_sum_years.title"),
      label: t("articles.data.lump_sum_years.label", name: result.series.name),
      rows: result.years.map { |row| [row.year, article_percent(row.change)] },
      short_names: year_names(result.years.map(&:year)) }
  end

  def article_vix_chart_words(chart)
    keys = [t("articles.data.vix_years.average"), t("articles.data.vix_years.followed")]
    title = t("articles.data.vix_years.chart")
    rows = chart.values.map { |year, levels| [year, *levels.map { article_number(it, precision: 1) }] }
    { title: title, label: title, keys: keys, texts: column_texts(series: keys, rows: rows),
      short_names: year_names(chart.values.keys) }
  end

  # A column for the first of two series, and a mark across it for the second. +years+ are named as in the table.
  def article_two_series_words(chart, title:, series:, years: chart.values.keys)
    { title: title, label: title, series: series,
      rows: years.zip(chart.values.values).map { |year, changes| [year, *changes.map { article_percent(it) }] },
      short_names: year_names(chart.values.keys) }
  end
end
