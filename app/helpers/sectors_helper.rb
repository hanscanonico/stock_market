# frozen_string_literal: true

module SectorsHelper
  def sectors_history_text(history)
    years = history.followed
    t("sectors.history.answer", total: years.size, first: years.last.year, last: years.first.year,
                                best: history.best_ahead_after, worst: history.worst_ahead_after,
                                again: t("sectors.history.again", count: history.best_again))
  end
end
