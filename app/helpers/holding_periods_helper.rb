# frozen_string_literal: true

module HoldingPeriodsHelper
  def holding_period_headline(row)
    t("holding_periods.headline", count: row.losses, total: row.total, years: row.years,
                                  start: month_name(row.worst.from), worst: article_percent(row.worst.yearly))
  end

  def month_name(month) = l(month, format: "%B %Y")

  def yearly_return_cell(change)
    tag.td(article_percent(change), class: article_change_class(change))
  end
end
