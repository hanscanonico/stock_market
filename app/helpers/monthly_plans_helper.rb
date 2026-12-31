# frozen_string_literal: true

module MonthlyPlansHelper
  def monthly_plans_headline(index)
    period = index.shortest
    t("monthly_plans.headline", amount: article_money(Assets::MonthlyPlansService::AMOUNT, index.currency),
                                years: period.years, paid: article_money(period.paid, index.currency),
                                median: article_money(period.median, index.currency),
                                losing: period.losing, total: period.total,
                                worst: article_money(period.worst.value, index.currency),
                                from: l(period.worst.from, format: "%B %Y"), to: l(period.worst.to, format: "%B %Y"))
  end

  def monthly_plans_chart_words(index)
    years = index.chart.values.keys
    series = %w[value paid].map { t("monthly_plans.starts.#{it}") }
    rows = index.chart.values.map { |year, amounts| [year, *amounts.map { article_money(it, index.currency) }] }
    title = t("monthly_plans.starts.chart", amount: article_money(Assets::MonthlyPlansService::AMOUNT, index.currency))
    { title: title, label: "#{index.name}, #{title}", keys: series, texts: column_texts(series: series, rows: rows),
      short_names: year_names(years), currency: index.currency }
  end

  def monthly_plan_cell(plan, currency)
    years = tag.span("#{plan.from.year}–#{plan.to.year}", class: "period-table-note")
    tag.td(safe_join([article_money(plan.value, currency), years], " "))
  end
end
