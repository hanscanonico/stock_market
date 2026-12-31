# frozen_string_literal: true

module DogsOfTheDowHelper
  def dogs_date(date) = l(date, format: :session)
  def dogs_day(date) = l(date, format: t("dogs_of_the_dow.day"))
  def dogs_change(change) = article_percent(change&.round(1))

  def dogs_record_text(record)
    t("dogs_of_the_dow.record_html", first: record.first_year, last: record.last_year, ahead: record.ahead,
                                     total: record.total, yearly: dogs_change(record.yearly),
                                     fund_yearly: dogs_change(record.fund_yearly))
  end

  def dogs_chart_words(chart)
    title = t("dogs_of_the_dow.chart")
    { title: title, label: title, series: %w[dogs fund].map { t("dogs_of_the_dow.columns.#{it}") },
      rows: chart.values.map { |year, changes| [year, *changes.map { dogs_change(it) }] },
      short_names: every_other_name(chart.values.keys) }
  end

  def dogs_ranked_text(year, checked_on)
    checked = (t("dogs_of_the_dow.reading.checked", date: dogs_date(checked_on)) if checked_on)
    [t("dogs_of_the_dow.reading.ranked", year: year.year, previous: year.year - 1),
     checked || t("dogs_of_the_dow.reading.unchecked")].join(" ")
  end

  def dogs_coming_text(year)
    set_on = dogs_date(year.ranked_on) if year.ranked_on
    return t("dogs_of_the_dow.provisional", previous: year.year - 1, date: set_on) if year.provisional

    [(t("dogs_of_the_dow.set_on", date: set_on) if set_on),
     t("dogs_of_the_dow.starts", year: year.year)].compact.join(" ")
  end
end
