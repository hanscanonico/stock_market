# frozen_string_literal: true

# The last [date, close] of each finished day, week, month or year, from daily bars.
module PeriodCloses
  PERIODS = { day: :itself, week: :end_of_week, month: :end_of_month, year: :end_of_year }.freeze

  private

  def period_closes(bars, period)
    return [] if bars.empty?

    closes = bars.to_h { |date, close| [date.public_send(PERIODS.fetch(period)), [date, close]] }
    last_day = closes.keys.last
    closes.delete(last_day) unless ExchangeSession.last_close?(bars.last.first, last_day)
    closes.values
  end
end
