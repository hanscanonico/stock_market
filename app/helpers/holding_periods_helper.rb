# frozen_string_literal: true

module HoldingPeriodsHelper
  def holding_period_headline(row)
    t("holding_periods.headline", count: row.losses, total: row.total, years: row.years,
                                  start: month_name(row.worst.from), worst: article_percent(row.worst.yearly))
  end

  def holding_periods_chart_words(index)
    returns = index.chart.values
    { kind: "range-chart",
      title: t("holding_periods.chart.title"), label: t("holding_periods.chart.label", name: index.name),
      keys: [t("holding_periods.chart.range"), t("holding_periods.chart.median")],
      series: %w[worst median best].map { |figure| t("holding_periods.chart.#{figure}") },
      rows: returns.map do |years, (worst, best, median)|
        [t("holding_periods.years", count: years), *[worst, median, best].map { article_percent(it) }]
      end,
      short_names: returns.keys }
  end

  def holding_period_losses(row)
    return "—" unless row

    count = tag.span(t("holding_periods.losses", count: row.losses, total: row.total), class: "period-table-note")
    safe_join([article_percent(row.loss_share, signed: false, precision: 0), count], " ")
  end

  # Inflation is deducted where consumer prices of the index's currency are stored.
  def holding_periods_reading(note, page)
    real = page.after_inflation
    return t("holding_periods.reading.#{note}") unless note == "costs" && real

    t("holding_periods.reading.costs_after_inflation", month: month_name(real.last_month))
  end

  def month_name(month) = l(month, format: "%B %Y")

  def yearly_return_cell(change)
    tag.td(article_percent(change), class: article_change_class(change))
  end
end
