# frozen_string_literal: true

module ClockChangesHelper
  def clock_change_answer(market)
    averages = market.seasons.to_h { |season| [season.name, article_percent(season.changes.average, precision: 2)] }
    seasons = averages.one? ? averages.keys.first : :both
    t("clock_changes.answer.#{seasons}", index: market.index_name, year: market.first_year, **averages,
                                         any: article_percent(market.any_day.average, precision: 2))
  end

  def clock_change_worst(market)
    return if market.seasons.any? { |season| season.without_worst.average.nil? }

    spring, fall = market.seasons
    t("clock_changes.worst", spring_worst: worst_clock_change(spring), fall_worst: worst_clock_change(fall),
                             spring: article_percent(spring.without_worst.average, precision: 2),
                             fall: article_percent(fall.without_worst.average, precision: 2))
  end

  def clock_changes_chart_words(market)
    { title: t("clock_changes.years.chart.title"),
      label: t("clock_changes.years.chart.label", index: market.index_name),
      rows: market.days.map { |day| [l(day.date, format: :session), article_percent(day.move, precision: 2)] },
      short_names: first_of_each_year(market.days) }
  end

  # A change with a second line below it.
  def noted_change(change, note)
    return "—" if change.nil?

    safe_join([tag.span(article_percent(change, precision: 2), class: article_change_class(change, precision: 2)),
               tag.span(note, class: "period-table-note")], " ")
  end

  def noted_day(day) = noted_change(day&.move, day && l(day.date, format: :day))

  def noted_hours(view, date)
    opening, closing = TradingHours.seen_from(view.other_city, view.city, date)
                                   .map { |time| l(time, format: t("market_dates.hour_format")) }
    safe_join([opening, tag.span(t("clock_changes.hours.until", hour: closing), class: "period-table-note")], " ")
  end

  private

  def first_of_each_year(days)
    years = days.map { |day| day.date.year }
    names = years.uniq.zip(year_names(years.uniq)).to_h
    years.map { |year| names.delete(year) }
  end

  def worst_clock_change(season)
    t("clock_changes.worst_change", month: month_and_year(season.worst.date),
                                    change: article_percent(season.worst.move, precision: 2))
  end
end
