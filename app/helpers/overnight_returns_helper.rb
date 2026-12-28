# frozen_string_literal: true

module OvernightReturnsHelper
  DAY_TRADING_STUDY = "https://ideas.repec.org/p/fgv/eesptd/525.html"

  def growth_percent(growth) = (growth - 1) * 100

  def day_trading_text(market)
    amounts = { stake: 1, session: market.total.session, after_costs: market.session_after_costs }
              .transform_values { |growth| article_money(growth * OvernightReturns::IndexPage::STAKE, market.currency) }
    t("overnight_returns.day_trading.market_html", name: market.name, date: l(market.first_date, format: :session),
                                                   cost: order_cost, **amounts)
  end

  def day_trading_study_text
    link = link_to(t("overnight_returns.day_trading.study_link"), DAY_TRADING_STUDY, target: "_blank", rel: "noopener")
    t("overnight_returns.day_trading.study_html", link: link)
  end

  def order_cost = article_percent(OvernightReturns::IndexPage::ORDER_COST_PERCENT, signed: false, precision: 2)

  def split_this_year_text(market)
    t("overnight_returns.this_year_html", year: market.last_date.year, date: l(market.last_date, format: :session),
                                          night: article_percent(growth_percent(market.this_year.night)),
                                          session: article_percent(growth_percent(market.this_year.session)))
  end

  def split_total_text(market)
    total = market.total
    amounts = { stake: 1, night: total.night, session: total.session, whole: total.whole }
              .transform_values { |growth| article_money(growth * OvernightReturns::IndexPage::STAKE, market.currency) }
    t("overnight_returns.total_html", date: l(market.first_date, format: :session), **amounts)
  end

  def overnight_chart_words(market)
    stake = article_money(OvernightReturns::IndexPage::STAKE, market.currency)
    { title: growth_chart_title(stake),
      label: t("overnight_returns.chart.label", name: market.name, stake: stake),
      names: %w[night session whole].map { |part| t("overnight_returns.chart.#{part}") } }
  end

  def rising_shares_text(market)
    t("overnight_returns.rising", nights: article_percent(market.rising_nights, signed: false, precision: 0),
                                  sessions: article_percent(market.rising_sessions, signed: false, precision: 0))
  end
end
