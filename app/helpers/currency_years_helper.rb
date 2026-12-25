# frozen_string_literal: true

module CurrencyYearsHelper
  def live_year_attributes(page)
    page.now ? live_quotes_attributes("live_currency_year", live_currency_years_path(page.currency)) : {}
  end

  def currency_years_link(currency)
    link_to t("currency_years.title", in: t("currency_returns.in.#{currency}")), currency_years_path(currency)
  end
end
