# frozen_string_literal: true

module PerformersHelper
  def performer_month_address(month) = performer_month_path(month.year, month.strftime("%m"))

  def month_and_year(month) = l(month, format: "%B %Y")

  def performers_prices_note(page)
    page.now ? group_prices_note(page) : t("movers.session", date: l(page.session_date, format: :session))
  end

  def live_performers_attributes(page)
    page.now ? live_quotes_attributes("live_performers", live_performers_path) : {}
  end
end
