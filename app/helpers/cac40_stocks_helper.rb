# frozen_string_literal: true

module Cac40StocksHelper
  # Beside prices that follow the market, each line gives its own date.
  def cac40_prices_note(page)
    date = l(page.session_date, format: :session)
    return t("group_returns.session", date: date) unless page.now

    [t("live_quotes.session_list_note"), t("cac40_stocks.order", date: date)].join(" ")
  end

  def live_cac40_attributes(page)
    page.now ? live_quotes_attributes("live_cac40", live_cac40_stocks_path(period: page.period)) : {}
  end
end
