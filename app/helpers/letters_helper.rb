# frozen_string_literal: true

module LettersHelper
  # The high and the latest close are those of the fall only while it is under way.
  def letter_arrival_entered(arrival)
    entered = l(arrival.entered_on, format: :long)
    return t("letter_mailer.arrival.entered_over", fall: arrival.size, entered: entered) unless arrival.under_way?

    dates = { entered: arrival.entered_on, high_date: arrival.high.date, date: arrival.last_date }
    figures = { high_close: arrival.high.close, close: arrival.last_close }.transform_values { article_number(it) }
    t("letter_mailer.arrival.entered", **dates.transform_values { |date| l(date, format: :long) }, **figures,
                                       fall: arrival.size, change: article_percent(arrival.change))
  end
end
