# frozen_string_literal: true

module StreaksHelper
  def streak_date(streak, unit) = l(streak.last_date, format: t("extremes.dates.#{unit}"))

  def current_streak_text(unit, streak)
    t("streaks.current.#{unit}.#{streak.rising? ? 'rises' : 'falls'}",
      count: streak.length, date: written_streak_date(streak, unit), change: article_gap(streak.change))
  end

  def day_run_as_of(run, live)
    return t("streaks.at_price") if live.moving? && run.last_date == live.date

    t("streaks.now", date: l(run.last_date, format: :session))
  end

  # Nil for a run of one.
  def previous_streak_text(index, unit, current)
    return if current.length == 1

    streak = index.units.fetch(unit).before(current)
    return t("streaks.previous.none", year: index.first_date.year) unless streak

    t("streaks.previous.#{unit}", length: streak.length, date: written_streak_date(streak, unit))
  end

  def streaks_chart_words(index)
    years = index.years
    { title: t("streaks.chart.title"), label: t("streaks.chart.label", name: index.name, from: years.keys.first),
      texts: years.map do |year, (rises, falls)|
        [year.to_s, t("streaks.chart.rises", count: rises), t("streaks.chart.falls", count: falls)]
      end,
      short_names: year_names(years.keys) }
  end

  private

  def written_streak_date(streak, unit) = l(streak.last_date, format: unit == :month ? "%B %Y" : :session)
end
