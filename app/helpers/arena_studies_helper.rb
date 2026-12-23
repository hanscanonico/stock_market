# frozen_string_literal: true

module ArenaStudiesHelper
  # +study+ is a key of Arena::Studies.pages, such as "win-rate".
  def arena_study_link(study)
    link_to t("arena.#{study.underscore}.headline"), public_send("arena_#{study.underscore}_path")
  end

  # What the study found, in the sentence that opens its page.
  def arena_study_answer(study, page)
    public_send("arena_#{study.underscore}_answer", page)
  end

  def arena_stop_loss_answer(page)
    shown = page.shown
    t("arena.stop_loss.verdict", stop: shown.percent, total: shown.total, more: shown.more, same: shown.same,
                                 less: shown.less)
  end
end
