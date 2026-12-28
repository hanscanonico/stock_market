# frozen_string_literal: true

module ArenaPortfoliosHelper
  def arena_portfolios_answer(page)
    total = page.tested.size
    calmer = page.calmer.size
    since = l(page.starts_on, format: t("arena.portfolios.month"))
    [t("arena.portfolios.winners", count: page.winners.size, total: total, since: since),
     calmer == total ? t("arena.portfolios.all_calmer") : t("arena.portfolios.calmer", count: calmer)].join(" ")
  end

  # The one that made the most, then the one that fell the least.
  def arena_portfolios_extremes(page)
    best = t("arena.portfolios.best", portfolio: page.best.portfolio.in_text, stake: arena_money(Arena::Backtest::STAKE),
                                      value: arena_money(page.best.value), market: arena_money(page.market.value))
    calmest = t("arena.portfolios.calmest", portfolio: page.calmest.portfolio.in_text,
                                            drop: arena_pct(page.calmest.drop), market: arena_pct(page.market.drop))
    [best, calmest].map(&:upcase_first).join(" ")
  end

  # From one stored result to all those of its kind.
  def arena_all_tests_link(backtest)
    return link_to(t("arena.portfolios.see_all"), arena_portfolios_path) if backtest.portfolio

    link_to t("arena.examples.all"), arena_examples_path
  end

  def arena_portfolio_makeup(portfolio)
    portfolio.parts.map { |part| arena_portfolio_part(part) }.to_sentence
  end

  # Such as "60% US stocks".
  def arena_portfolio_part(part)
    t("arena.portfolios.part", percent: arena_quantity(part.percent, precision: 2),
                               kind: t("arena.portfolios.funds.#{part.symbol.downcase}"))
  end
end
