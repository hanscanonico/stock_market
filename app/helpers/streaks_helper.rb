# frozen_string_literal: true

module StreaksHelper
  def streak_date(streak, unit) = l(streak.last_date, format: t("extremes.dates.#{unit}"))

  def current_streak_text(unit, streak)
    t("streaks.current.#{unit}.#{streak.rising? ? 'rises' : 'falls'}",
      count: streak.length, date: written_streak_date(streak, unit), change: article_percent(streak.change))
  end

  def previous_streak_text(unit, streak, first_date:)
    return t("streaks.previous.none", year: first_date.year) unless streak

    t("streaks.previous.#{unit}", length: streak.length, date: written_streak_date(streak, unit))
  end

  private

  def written_streak_date(streak, unit) = l(streak.last_date, format: unit == :month ? "%B %Y" : :session)
end
