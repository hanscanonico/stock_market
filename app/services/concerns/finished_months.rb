# frozen_string_literal: true

# Closes at the end of each month, from daily [date, close] bars.
module FinishedMonths
  # At Easter 1997 the CAC 40's last close of March came 4 days before the end of the month.
  MONTH_END_DAYS = 4

  private

  # The newest month is left out: only a bar of a later month proves that a month is over.
  def month_ends(bars)
    last_bars = bars.to_h { |date, close| [date.beginning_of_month, [date, close]] }.to_a[...-1]
    complete = last_bars.select { |month, (date, _)| month.end_of_month - date <= MONTH_END_DAYS }
    complete.to_h { |month, (_, close)| [month, close] }
  end

  # The newest month, up to its last close.
  def month_under_way(bars)
    date, close = bars.last
    month = date.all_month
    return unless (before = month_ends(bars)[month.first << 1])

    PeriodUnderWay.new(first_day: month.first, last_day: month.last, change: ((close / before) - 1) * 100, as_of: date)
  end
end
