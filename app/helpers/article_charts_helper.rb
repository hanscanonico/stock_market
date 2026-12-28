# frozen_string_literal: true

module ArticleChartsHelper
  def article_years_chart_words(result)
    years = result.chart.values
    { title: t("articles.data.calendar_returns.chart.title"),
      label: t("articles.data.calendar_returns.chart.label", name: result.series.name),
      rows: years.map { |row, (change)| [article_year_label(row), article_percent(change)] },
      short_names: year_names(years.keys.map(&:year)) }
  end
end
