# frozen_string_literal: true

module StockFallsHelper
  def rise_counts(rises)
    rises.transform_values { |rise| t("holding_periods.losses", count: rise.count, total: rise.total) }
  end

  def stock_falls_chart_words(chart, rises)
    title = t("stock_falls.chart.title")
    counts = rise_counts(rises)
    rows = chart.values.map do |market, (average)|
      rose = t("stock_falls.chart.rose", count: counts[market]) if counts[market]
      [t("stock_falls.markets.#{market}"), article_percent(average), rose].compact
    end
    short_names = chart.values.keys.map { t("stock_falls.short_names.#{it}") }
    { title: title, label: title, rows: rows, short_names: short_names, kind: "column-chart-wrapped" }
  end

  def correlation_figure(value)
    article_number(value&.round(2)&.+(0.0)).sub("-", "−")
  end
end
