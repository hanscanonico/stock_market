# frozen_string_literal: true

module WeekdaysHelper
  def weekday_name(weekday) = t("weekdays.names")[weekday]

  def weekday_average(value, signed: true) = article_percent(value, signed: signed, precision: 2)

  def weekday_extremes_text(window, key, **)
    days = { best: window.best, worst: window.worst }
    averages = days.to_h { |side, weekday| [:"#{side}_average", weekday_average(window.average(weekday))] }
    t("weekdays.#{key}", **days.transform_values { |weekday| weekday_name(weekday) }, **averages, **)
  end
end
