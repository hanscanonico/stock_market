# frozen_string_literal: true

module ArenaTradingCostsHelper
  def arena_trading_costs_answer(page)
    shown = page.shown
    t("arena.trading_costs.answer", cost: arena_cost(shown.cost_pct), lost: arena_share(shown.lost_pct),
                                    total: page.total, free: page.free.beat, beat: shown.beat)
  end

  def arena_costliest_test(page)
    test = page.costliest
    example = page.costliest_example
    t("arena.trading_costs.by_strategy.costliest_html",
      test: link_to(example.name, arena_example_path(**example.path_params)), orders: arena_count(test.orders),
      paid: arena_cost(test.paid_pct), final: arena_money(test.final_value), free: arena_money(test.free_value))
  end

  # Some money is always left, so a share never rounds up to 100%.
  def arena_lost(share_pct) = share_pct > 99 ? ">\u00A0#{arena_share(99)}" : arena_share(share_pct)

  # The cost of an order, such as "0.25%".
  def arena_cost(cost_pct) = arena_share(cost_pct, precision: 2)

  def arena_levels_note(page)
    t("arena.trading_costs.levels.note", **page.counts, shares: arena_charged("stock"), crypto: arena_charged("crypto"))
  end

  def arena_your_costs_legend
    t("arena.trading_costs.yours.legend", years: Arena::TradingCostsPage::YEARS, large: arena_cost(0.5),
                                          small: arena_cost(0.05))
  end

  # What the tests of a category pay on each order.
  def arena_charged(category)
    fees = Arena::FeeSchedule.for(category)
    arena_cost((fees.commission_bps + fees.slippage_bps) / 100.0)
  end
end
