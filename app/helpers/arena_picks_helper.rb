# frozen_string_literal: true

module ArenaPicksHelper
  def arena_picks_summary(picks)
    sample = t("arena.picks.sample", measured: arena_count(picks.measured), date: l(picks.since, format: :session))
    [*arena_picks_verdict(picks), sample].join(" ")
  end

  def arena_count(value) = number_with_delimiter(value, delimiter: t("articles.data.format.delimiter"))

  private

  def arena_picks_verdict(picks)
    random = arena_share(picks.baseline.beat_pct)
    best = picks.ahead.first
    return [t("arena.picks.none", random: random)] unless best

    [t("arena.picks.best", name: best.name, share: arena_share(best.beat_pct), random: random),
     t("arena.picks.ahead", count: picks.ahead.size, total: picks.rivals.size)]
  end
end
