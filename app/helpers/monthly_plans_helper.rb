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

  def monthly_plan_cell(plan, currency)
    years = tag.span("#{plan.from.year}–#{plan.to.year}", class: "period-table-note")
    tag.td(safe_join([article_money(plan.value, currency), years], " "))
  end
end
