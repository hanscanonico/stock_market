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
    reasons = [("few" if page.top_share_pct), "cash", "unbeaten"].compact
    reasons.map { |reason| t("arena.buy_and_hold.why.#{reason}", **figures) }
  end
end
