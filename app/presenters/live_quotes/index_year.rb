# frozen_string_literal: true

module LiveQuotes
  # An index and what a year under way has brought it by the close of +last_date+, in %. Nil before its first close.
  IndexYear = Data.define(:symbol, :year, :change, :last_date) do
    def so_far(live)
      PeriodSoFar.new(change: change, as_of: last_date, last_day: Date.new(year, 12, 31), live: live) if change
    end
  end
end
