# frozen_string_literal: true

module ArenaRecordHelper
  def arena_record_summary(record)
    sentences = [t("arena.record.total", strategies: record.tallies.size, finished: arena_count(record.finished),
                                         beaten: arena_count(record.beaten), date: arena_date(record.since)),
                 t("arena.record.ahead", count: record.ahead.size)]
    if record.baseline
      sentences << t("arena.record.random", beaten: record.baseline.beaten, finished: record.baseline.finished)
    end
    sentences.join(" ")
  end

  def arena_record_answer(record)
    t("arena.record.answer", beaten: arena_count(record.beaten), finished: arena_count(record.finished))
  end
end
