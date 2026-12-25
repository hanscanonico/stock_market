# frozen_string_literal: true

module GroupReturnsHelper
  def group_return(change, period) = coloured_return(change, precision: group_precision(period))

  def coloured_return(change, precision: 1)
    return "—" if change.nil?

    tag.span(article_percent(change, precision: precision), class: group_return_class(change.round(precision)))
  end

  def group_prices_note(page)
    date = l(page.session_date, format: :session)
    return t("group_returns.session", date: date) unless page.now

    [t("live_quotes.list_note"), t("group_returns.order", date: date)].join(" ")
  end

  # The day for the header of the prices. +stored+ is that of the closes the page was worked out from.
  def common_close(now, rows, stored) = now ? now.common_close(rows, stored) : stored
  def page_close(page) = common_close(page.now, page.rows, page.session_date)

  def live_group_attributes(page)
    return {} unless page.now

    live_quotes_attributes("live_group_returns",
                           live_group_returns_path(group: page.group, period: page.period, noted: page_close(page)))
  end

  def group_row_id(row) = "#{row.symbol.parameterize(separator: '_')}_row"

  def group_percent(change, period) = article_percent(change, precision: group_precision(period))

  def group_period_header(period, page)
    label = t("group_returns.periods.#{period}", year: page.year)
    path = url_for(period: (period unless period == page.class::PERIODS.first))
    sort = "descending" if period == page.period
    link = link_to(label, path, title: t("group_returns.sort"))
    tag.th(link, scope: "col", class: "asset-table-return", aria: { sort: sort })
  end

  private

  def group_precision(period) = GroupReturns::IndexPage::PRECISIONS.fetch(period)

  def group_return_class(shown)
    return if shown.zero?

    shown.negative? ? "negative" : "positive"
  end
end
