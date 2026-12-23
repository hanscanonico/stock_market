# frozen_string_literal: true

module ArenaLastYearsBestHelper
  def arena_last_years_best_answer(page)
    t("arena.last_years_best.tally", first: page.first, total: page.total, chance: page.by_chance.round)
  end
end
