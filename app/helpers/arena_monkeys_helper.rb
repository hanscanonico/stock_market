# frozen_string_literal: true

# The words that set a result against 1,000 monkeys, the same on every page (docs/adr/0046-arena-monkeys.md).
module ArenaMonkeysHelper
  # "Ahead of 97% of 1,000 monkeys"; "ahead of 97%" +as: :cell+, under a column that names them; "ahead of 97% of
  # monkeys" +as: :short+, folded under another figure on a phone.
  def arena_monkeys(place, as: :place)
    t("arena.monkeys.#{as}.#{place.standing}", share: arena_monkey_share(place)) if place
  end

  def arena_monkey_share(place) = arena_share(place.share, precision: place.share_precision)

  def arena_claude_monkeys(place)
    t("arena.monkeys.claude", share: arena_monkey_share(place), verdict: t("arena.monkeys.verdict.#{place.verdict}"))
  end

  def arena_monkeys_by_luck(agents)
    t("arena.monkeys.luck", count: agents, share: arena_share(Arena::Monkeys.one_above_by_luck(agents) * 100))
  end

  def arena_daily_costs(costs)
    t("arena.monkeys.daily_costs", fees: arena_money(costs.fees), date: l(costs.since, format: :session),
                                   share: arena_share(costs.share_pct, precision: 1))
  end
end
