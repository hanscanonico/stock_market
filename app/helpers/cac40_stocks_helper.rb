# frozen_string_literal: true

module Cac40StocksHelper
  WHOLE_PERCENT_PERIODS = %i[five_years ten_years].freeze

  def group_return(change, period)
    return "—" if change.nil?

    precision = period.in?(WHOLE_PERCENT_PERIODS) ? 0 : 1
    tag.span(article_percent(change, precision: precision), class: group_return_class(change.round(precision)))
  end

  def group_risen(page) = t("cac40_stocks.risen", count: page.risen, total: page.compared)

  def group_period_header(period, page)
    label = t("cac40_stocks.periods.#{period}", year: page.year)
    path = period == Cac40Stocks::IndexPage::PERIODS.first ? cac40_stocks_path : cac40_stocks_path(period: period)
    sort = "descending" if period == page.period
    tag.th(link_to(label, path, title: t("cac40_stocks.sort")), scope: "col", aria: { sort: sort })
  end

  private

  def group_return_class(shown)
    return if shown.zero?

    shown.negative? ? "negative" : "positive"
  end
end
