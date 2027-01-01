# frozen_string_literal: true

module ArenaBuyAndHoldHelper
  def arena_buy_and_hold_answer(page)
    t("arena.buy_and_hold.answer", stocks: arena_count(page.stocks), strategies: page.strategies,
                                   beat: arena_share(page.beat_pct), total: arena_count(page.total))
  end

  # Why holding is hard to beat, in this period's figures.
  def arena_buy_and_hold_reasons(page)
    figures = { stocks: arena_count(page.stocks), strategies: page.strategies, unbeaten: arena_count(page.unbeaten),
                rose: arena_share(100 - page.holding.lost_pct), top: page.top_stocks,
                share: arena_share(page.top_share_pct) }
    reasons = [("few" if page.top_share_pct), ("cash" if page.holding.lost_pct < 50), "unbeaten"].compact
    reasons.map { |reason| t("arena.buy_and_hold.why.#{reason}", **figures) }
  end

  def arena_buy_and_hold_calm(page)
    return unless page.calm_cost_pct

    body = t("arena.buy_and_hold.calmer.body", share: arena_share(page.fell_less_pct),
                                               paid: arena_share(page.calm_cost_pct))
    beat = page.same_fall_beat_pct or return body
    "#{body} #{t('arena.buy_and_hold.calmer.same_fall', share: arena_share(beat))}"
  end

  def arena_buy_and_hold_interest(page)
    cash = page.with_interest
    return t("arena.buy_and_hold.method.interest") unless cash

    t("arena.buy_and_hold.method.interest_estimate",
      rate: arena_share(cash.rate, precision: 1), beat: arena_share(cash.beat_pct), now: arena_share(page.beat_pct),
      strategy: cash.idlest.template.name, median: arena_money(cash.median.round(-3)),
      without: arena_money(cash.idlest.median.round(-3)))
  end

  def arena_strategy_on_stocks(stocks, name)
    t("arena.buy_and_hold.strategy.answer",
      name: name, beat: arena_share(stocks.beat_pct), calmer: arena_share(stocks.fell_less_pct),
      stake: arena_money(Arena::Backtest::STAKE), median: arena_money(stocks.median),
      holding: arena_money(stocks.holding_median))
  end
end
