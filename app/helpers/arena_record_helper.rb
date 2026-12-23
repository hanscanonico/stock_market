# frozen_string_literal: true

module ArenaRecordHelper
  def arena_record_summary(record)
    sentences = [t("arena.record.total", date: arena_date(record.since), rounds: record.rounds_count,
                                         share: arena_share(record.beaten_pct)),
                 t("arena.record.ahead", count: record.ahead.size, strategies: record.tallies.size)]
    if record.baseline
      sentences << t("arena.record.random", beaten: record.baseline.beaten, finished: record.baseline.finished)
    end
    sentences.join(" ")
  end

  def arena_record_answer(record)
    t("arena.record.answer", share: arena_share(record.beaten_pct))
  end

  # The figures so far, for search engines. A frame has no head to put them in.
  def arena_home_description(leaderboard)
    record = leaderboard.record unless turbo_frame_request?
    return t("seo.alpha_arena.description") unless record&.any?

    t("seo.alpha_arena.answer", share: arena_share(record.beaten_pct))
  end

  def arena_results_description(record)
    return t("arena.results.seo.description") unless record.any?

    t("arena.results.seo.answer", rounds: record.rounds_count, date: arena_date(record.since),
                                  share: arena_share(record.beaten_pct))
  end
end
