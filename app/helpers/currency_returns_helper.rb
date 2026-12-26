# frozen_string_literal: true

module CurrencyReturnsHelper
  def dollar_move(page)
    t("currency_returns.dollar.#{page.dollar_direction}",
      change: group_percent(page.dollar_change.abs, page.period).delete_prefix("+"),
      against: t("currency_returns.against.#{page.currency}"))
  end

  def live_rate_note(page)
    return unless page.current_rate

    t("currency_returns.rate_now", rate: article_money(page.current_rate, page.code, precision: 4))
  end

  def live_currency_attributes(page)
    return {} unless page.now

    path = live_currency_returns_path(currency: page.currency, period: page.period, noted: page.common_close)
    live_quotes_attributes("live_currency_returns", path)
  end
end
