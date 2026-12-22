# frozen_string_literal: true

# The last [date, close] of each day, week, month or year, from daily bars.
module PeriodCloses
  PERIODS = { day: :itself, week: :beginning_of_week, month: :beginning_of_month, year: :beginning_of_year }.freeze

  private

  def period_closes(bars, period)
    closes = bars.to_h { |date, close| [date.public_send(PERIODS.fetch(period)), [date, close]] }.values
    period == :day ? closes : closes[...-1] # only a later close proves that a period is over
  end
end
