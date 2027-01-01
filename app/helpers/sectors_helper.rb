# frozen_string_literal: true

module SectorsHelper
  def sectors_history_text(history)
    years = history.followed
    t("sectors.history.answer", total: years.size, first: years.last.year, last: years.first.year,
                                best: history.best_ahead_after, worst: history.worst_ahead_after,
                                again: t("sectors.history.again", count: history.best_again))
  end

  def sectors_chart_words(history)
    years = history.followed.reverse
    { title: t("sectors.history.chart.title"), label: t("sectors.history.chart.title"), unit: false,
      rows: years.map { |year| [year.year, Sectors::IndexPage.name_of(year.best.symbol), sector_gap_text(year)] },
      short_names: year_names(years.map(&:year)) }
  end

  private

  def sector_gap_text(year)
    t("sectors.history.chart.gap", gap: article_percent(year.best.next_gap, unit: false), year: year.year + 1)
  end
end
