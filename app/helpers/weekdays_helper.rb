# frozen_string_literal: true

module WeekdaysHelper
  def weekday_name(weekday) = t("weekdays.names")[weekday]

  def weekdays_chart_words(index)
    { title: t("weekdays.chart.title"), label: t("weekdays.chart.label", name: index.name),
      series: [t("weekdays.chart.history", year: index.first_date.year),
               t("weekdays.chart.latest", count: Assets::WeekdaysService::RECENT_YEARS.last)],
      rows: index.chart.values.map do |weekday, averages|
        [weekday_name(weekday).capitalize, *averages.map { weekday_average(it) }]
      end,
      short_names: t("weekdays.short_names").compact }
  end

  def weekday_average(value, signed: true) = article_percent(value, signed: signed, precision: 2)

  def weekday_extremes_text(window, key, **)
    days = { best: window.best, worst: window.worst }
    averages = days.to_h { |side, weekday| [:"#{side}_average", weekday_average(window.average(weekday))] }
    t("weekdays.#{key}", **days.transform_values { |weekday| weekday_name(weekday) }, **averages, **)
  end
end
