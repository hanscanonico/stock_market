# frozen_string_literal: true

module GroupReturnsHelper
  def group_return(change, period) = coloured_return(change, precision: group_precision(period))

  def coloured_return(change, precision: 1)
    return "—" if change.nil?

    tag.span(article_percent(change, precision: precision), class: group_return_class(change.round(precision)))
  end

  def group_row_id(row) = "#{row.symbol.parameterize(separator: '_')}_row"

  def group_percent(change, period) = article_percent(change, precision: group_precision(period))

  def group_period_header(period, page)
    label = t("group_returns.periods.#{period}", year: page.year)
    path = url_for(period: (period unless period == page.class::PERIODS.first))
    sort = "descending" if period == page.period
    tag.th(link_to(label, path, title: t("group_returns.sort")), scope: "col", aria: { sort: sort })
  end

  private

  def group_precision(period) = GroupReturns::IndexPage::PRECISIONS.fetch(period)

  def group_return_class(shown)
    return if shown.zero?

    shown.negative? ? "negative" : "positive"
  end
end
