# frozen_string_literal: true

module ExtremesHelper
  def extreme_date(move, unit, symbol)
    date = l(move.date, format: t("extremes.dates.#{unit}"))
    unit == :day && symbol == Markets::TradingDays::INDEX ? link_to(date, market_day_address(move.date)) : date
  end

  def rank_now_text(page, live, side, rank, texts:)
    t("#{texts}.today#{'_so_far' if live.moving?}.#{side}", rank: rank, year: page.first_date.year)
  end

  def extreme_past_year_text(index)
    moves = { worst: index.worst_day, best: index.best_day }
    t("extremes.past_year", **moves.transform_values { |move| article_percent(move.change) },
                            **moves.to_h { |side, move| [:"#{side}_date", l(move.date, format: :session)] })
  end

  def extremes_chart_words(index)
    years = index.yearly_days
    { title: t("extremes.chart.title"), label: t("extremes.chart.label", name: index.name, from: years.keys.first),
      rows: years.map { |year, (worst, best)| [year, year_day_text(:worst, worst), year_day_text(:best, best)] },
      short_names: year_names(years.keys) }
  end

  private

  def year_day_text(side, day)
    return t("extremes.chart.none.#{side}") unless day

    t("extremes.chart.#{side}", change: article_percent(day.change), date: l(day.date, format: t("extremes.chart.day")))
  end
end
