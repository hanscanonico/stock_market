# frozen_string_literal: true

module DogsOfTheDowHelper
  def dogs_date(date) = l(date, format: :session)
  def dogs_change(change) = article_percent(change&.round(1))

  def dogs_record_text(record)
    t("dogs_of_the_dow.record_html", first: record.first_year, last: record.last_year, ahead: record.ahead,
                                     total: record.total, yearly: dogs_change(record.yearly),
                                     fund_yearly: dogs_change(record.fund_yearly))
  end

  def dogs_coming_text(year)
    set_on = dogs_date(year.ranked_on) if year.ranked_on
    return t("dogs_of_the_dow.provisional", previous: year.year - 1, date: set_on) if year.provisional

    [(t("dogs_of_the_dow.set_on", date: set_on) if set_on),
     t("dogs_of_the_dow.starts", year: year.year)].compact.join(" ")
  end
end
