# frozen_string_literal: true

# The dates on which New York would shut for the closing days it keeps today, by the rule of each since 1950. The others
# of the past (elections, funerals, storms) are left out (docs/adr/0072-stock-market-holidays.md).
module NewYorkHolidayRules
  HOLIDAYS = %i[new_year martin_luther_king presidents good_friday memorial juneteenth independence labor thanksgiving
                christmas].freeze
  FIRST_YEARS = { martin_luther_king: 1998, presidents: 1971, juneteenth: 2022 }.freeze
  # The year Memorial Day moved from May 30 to the last Monday of May.
  MONDAY_MEMORIAL = 1971

  class << self
    # { holiday => date }, in the order of the year. A Saturday's New Year's Day has none.
    def on(year)
      {
        new_year: new_year(year), martin_luther_king: nth_monday(year, 1, 3), presidents: nth_monday(year, 2, 3),
        good_friday: easter(year) - 2, memorial: memorial(year), juneteenth: observed(Date.new(year, 6, 19)),
        independence: observed(Date.new(year, 7, 4)), labor: nth_monday(year, 9, 1),
        thanksgiving: nth_weekday(year, 11, 4, 4), christmas: observed(Date.new(year, 12, 25))
      }.select { |holiday, date| date && year >= FIRST_YEARS.fetch(holiday, year) }
    end

    private

    # A Saturday's holiday on the Friday before, a Sunday's on the Monday after.
    def observed(date)
      return date - 1 if date.saturday?

      date.sunday? ? date + 1 : date
    end

    # The exchange doesn't shut on the last session of a year.
    def new_year(year)
      date = Date.new(year, 1, 1)
      observed(date) unless date.saturday?
    end

    def memorial(year)
      return observed(Date.new(year, 5, 30)) if year < MONDAY_MEMORIAL

      last = Date.new(year, 5, 31)
      last - ((last.wday - 1) % 7)
    end

    def nth_monday(year, month, count) = nth_weekday(year, month, 1, count)

    def nth_weekday(year, month, wday, count)
      first = Date.new(year, month, 1)
      first + ((wday - first.wday) % 7) + (7 * (count - 1))
    end

    # The Gregorian computus (Meeus, Jones and Butcher).
    def easter(year)
      golden = year % 19
      century, rest = year.divmod(100)
      moon = paschal_moon(golden, century)
      week = (32 + (2 * (century % 4)) + (2 * (rest / 4)) - moon - (rest % 4)) % 7
      month, day = (moon + week - (7 * ((golden + (11 * moon) + (22 * week)) / 451)) + 114).divmod(31)
      Date.new(year, month, day + 1)
    end

    def paschal_moon(golden, century)
      ((19 * golden) + century - (century / 4) - ((century - ((century + 8) / 25) + 1) / 3) + 15) % 30
    end
  end
end
