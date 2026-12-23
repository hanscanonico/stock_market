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
end
