# frozen_string_literal: true

# From the calendar on nyse.com/trade/hours-calendars.
class NewYorkSession < ExchangeSession
  CITY = :new_york
  INDEXES = %w[^GSPC ^DJI ^IXIC ^RUT].freeze
  HOLIDAYS = by_date(
    new_year: %w[2027-01-01], martin_luther_king: %w[2027-01-18 2028-01-17], presidents: %w[2027-02-15 2028-02-21],
    good_friday: %w[2027-03-26 2028-04-14], memorial: %w[2027-05-31 2028-05-29], juneteenth: %w[2027-06-18 2028-06-19],
    independence: %w[2027-07-05 2028-07-04], labor: %w[2027-09-06 2028-09-04], thanksgiving: %w[2027-11-25 2028-11-23],
    christmas: %w[2026-12-25 2027-12-24 2028-12-25]
  )
  EARLY_CLOSES = days(%w[2026-12-24 2027-11-26 2028-07-03 2028-11-24])
  EARLY_CLOSE = "13:00"
  LAST_KNOWN_DAY = Date.new(2028, 12, 31)
end
