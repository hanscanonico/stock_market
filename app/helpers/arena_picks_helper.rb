# frozen_string_literal: true

module ArenaPicksHelper
  # The answer in a few sentences, above the table of strategies.
  def arena_picks_summary(picks)
    best = picks.rows.first
    verdict = t("arena.picks.#{best.baseline? ? 'none' : 'best'}",
                name: best.name, share: arena_share(best.beat_pct), random: arena_share(picks.baseline.beat_pct))
    ahead = t("arena.picks.ahead", count: picks.ahead.size, total: picks.rivals.size) unless best.baseline?
    sample = t("arena.picks.sample", measured: arena_count(picks.measured),
                                     date: l(picks.since, format: :session))
    [verdict, ahead, sample].compact.join(" ")
  end

  def arena_count(value) = number_with_delimiter(value, delimiter: t("articles.data.format.delimiter"))
end
