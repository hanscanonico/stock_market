# frozen_string_literal: true

module LiveQuotes
  # An index and what a year under way has brought it by the close of +last_date+, in %. Nil before its first close.
  IndexYear = Data.define(:symbol, :year, :change, :last_date) do
    def so_far(live)
      PeriodSoFar.new(change: change, as_of: last_date, last_day: Date.new(year, 12, 31), live: live) if change
    end

    # The next year takes over from its first session on.
    def newest(live)
      return so_far(live) unless live.day_in_progress && live.date.year > year

      PeriodSoFar.new(change: 0, as_of: last_date, last_day: live.date, live: live)
    end
  end
end
