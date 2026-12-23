# frozen_string_literal: true

module ArenaRankingHelper
  # The best strategy, then on how many assets holding made more: neither goes without the other.
  def arena_ranking_answer(page)
    best = page.best
    [t("arena.best_strategy.answer", strategy: best.template.name, place: arena_place(best.average_place),
                                     of: page.rows.size, first: Arena::BestStrategyPage::TOP, top: best.in_top,
                                     total: best.total),
     t("arena.best_strategy.holding", count: best.total - best.beat, total: best.total)].join(" ")
  end

  # An average place, such as "2.6".
  def arena_place(value) = number_with_precision(value, precision: 1)
end
