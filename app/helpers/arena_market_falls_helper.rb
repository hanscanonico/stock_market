# frozen_string_literal: true

module ArenaMarketFallsHelper
  def arena_market_falls_answer(page)
    t("arena.market_falls.tally", at_least: arena_share(Arena::MarketFallsPage::DEEP), less: arena_count(page.less),
                                  total: arena_count(page.total), ahead: arena_count(page.ahead),
                                  backs: arena_count(page.backs))
  end

  # "28 of 40", or a dash without any case.
  def arena_cases(count, total)
    total.zero? ? "—" : t("arena.trade_record.few", won: arena_count(count), closed: arena_count(total))
  end

  def arena_fall_dates(fall)
    t("arena.market_falls.one_by_one.dates", from: arena_month(fall.high_on), to: arena_month(fall.low_on))
  end

  def arena_fall_end(fall)
    return t("arena.market_falls.one_by_one.under_way") unless fall.back_on

    t("arena.market_falls.one_by_one.back", date: arena_month(fall.back_on))
  end

  def arena_month(date) = l(date, format: t("arena.market_falls.one_by_one.month"))
end
