# frozen_string_literal: true

module CurrencyReturnsHelper
  def other_currencies(page)
    others = page.class::CURRENCIES.keys - [page.currency]
    links = others.map { |currency| link_to(t("currency_returns.in.#{currency}"), yield(currency)) }
    line_of_links(t("currency_returns.also"), links)
  end

  def dollar_move(page)
    t("currency_returns.dollar.#{page.dollar_direction}",
      change: group_percent(page.dollar_change.abs, page.period).delete_prefix("+"),
      against: t("currency_returns.against.#{page.currency}"))
  end

  def currency_prices_note(page)
    return group_prices_note(page) unless page.current_rate

    rate = article_money(page.current_rate, page.code, precision: 4)
    [group_prices_note(page), t("currency_returns.rate_now", rate: rate)].join(" ")
  end

  def live_currency_attributes(page)
    return {} unless page.now

    path = live_currency_returns_path(currency: page.currency, period: page.period, noted: page.common_close)
    live_quotes_attributes("live_currency_returns", path)
  end
end
