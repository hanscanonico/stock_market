# frozen_string_literal: true

# From the calendar on euronext.com/en/trading/trading-hours-holidays, where a year is published in November.
class ParisSession < ExchangeSession
  CITY = :paris
  INDEXES = %w[^FCHI].freeze
  HOLIDAYS = by_date(christmas: %w[2026-12-25], new_year: %w[2027-01-01], good_friday: %w[2027-03-26],
                     easter_monday: %w[2027-03-29])
  EARLY_CLOSES = days(%w[2026-12-24 2026-12-31 2027-12-24 2027-12-31])
  EARLY_CLOSE = "14:05"
  LAST_KNOWN_DAY = Date.new(2027, 12, 31)
end
