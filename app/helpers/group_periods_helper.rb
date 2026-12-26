# frozen_string_literal: true

module GroupPeriodsHelper
  def cac40_month_address(month) = cac40_month_path(month.year, month.strftime("%m"))
  def largest_etf_month_address(month) = largest_etf_month_path(month.year, month.strftime("%m"))

  # The same ranking over other periods: the title just above says what it ranks.
  def other_periods(page, year_address:)
    # The last closes of a year keep it on the page until the first session of the next.
    links = (page.years - [page.year]).sort.reverse.map { |year| link_to(year, year_address.call(year)) }
    links << link_to(t("month_by_month").downcase_first, "#months", data: { turbo: false }) if page.months.any?
    line_of_links(t("other_periods"), links) if links.any?
  end

  def period_dates(page)
    first, last = [page.first_date, page.last_date].map { |date| l(date, format: :session) }
    t("performers.period_page.dates", first: first, last: last)
  end

  def group_returns_since(page)
    return unless page.since?

    t("group_returns.since", from: l(page.last_date, format: :session), to: l(page.session_date, format: :session))
  end
end
