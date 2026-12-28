# frozen_string_literal: true

module CurrencyYearsHelper
  def live_year_attributes(page)
    page.now ? live_quotes_attributes("live_currency_year", live_currency_years_path(page.currency)) : {}
  end

  def currency_years_chart_words(page)
    inside = t("currency_returns.in.#{page.currency}")
    returns = page.chart.values
    { title: t("currency_years.chart.title"), label: t("currency_years.chart.label", in: inside),
      series: [inside, t("currency_years.chart.dollars")],
      rows: returns.map { |year, values| [year, *values.map { article_percent(it) }] },
      short_names: returns.keys.map { |year| year if (year % 5).zero? } }
  end

  def currency_years_link(currency)
    link_to t("currency_years.title", in: t("currency_returns.in.#{currency}")), currency_years_path(currency)
  end
end
