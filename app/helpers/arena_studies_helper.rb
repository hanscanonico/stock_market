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

  def arena_portfolios_answer(page) = arena_classics_answer(page)
  def arena_rotations_answer(page) = arena_classics_answer(page)
  def arena_stop_loss_answer(page) = arena_limit_verdict("arena.stop_loss.verdict", page.shown)
  def arena_take_profit_answer(page) = arena_limit_verdict("arena.take_profit.verdict", page.shown)

  def arena_limit_verdict(key, shown)
    t(key, level: shown.percent, total: shown.total, more: shown.more, same: shown.same, less: shown.less,
           fell_less: shown.fell_less)
  end

  # The tests a limit changed the most, one way and the other, for those it did change.
  def arena_limit_extremes(scope, shown)
    sentences = %i[costliest most_helpful].filter_map do |extreme|
      pair = shown.public_send(extreme)
      pair && t("#{scope}.#{extreme}_html",
                test: link_to(pair.example.name, arena_example_path(**pair.example.path_params)),
                limited: arena_money(pair.limited.became), plain: arena_money(pair.plain.became))
    end
    safe_join(sentences, " ")
  end
end
