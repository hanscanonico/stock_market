# frozen_string_literal: true

module GroupMonthsHelper
  def cac40_month_address(month) = cac40_month_path(month.year, month.strftime("%m"))
  def largest_etf_month_address(month) = largest_etf_month_path(month.year, month.strftime("%m"))

  def month_page_since(page)
    return unless page.since?

    t("group_returns.since", from: l(page.last_date, format: :session), to: l(page.session_date, format: :session))
  end
end
