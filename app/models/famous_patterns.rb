# frozen_string_literal: true

# Famous patterns of the S&P 500 and the year a source made each known (docs/adr/0053-famous-patterns-since.md).
module FamousPatterns
  # +direction+ is 1 for days or years said to do better, -1 for worse. +page+ is the scope of the pattern's own page.
  Pattern = Data.define(:key, :year, :direction, :source, :page, :yearly) do
    def first_year_since = year + 1
  end

  # New York traded on Saturdays until 1952, and our prices lack those sessions.
  FIRST_YEAR = 1953
  # Of the extra before, in percent: under the first is gone, up to the second is weaker, above is still there.
  GONE_BELOW = 25
  WEAKER_UP_TO = 75
  # A share this many points from a limit or fewer may cross it with the coming closes.
  NEAR_LIMIT = 3
  # What's left beats chance past this many standard errors of the gap.
  CHANCE_MARGINS = 2

  # How often one pattern of pure luck passes the test, on the side it predicts: about 2.3%.
  def self.lucky_pass = Math.erfc(CHANCE_MARGINS / Math.sqrt(2)) / 2

  # N in "one time in N", for one pattern or for at least one of +count+.
  def self.odds_of_luck(count = 1) = (1 / (1 - ((1 - lucky_pass)**count))).round

  CROSS = "https://doi.org/10.2469/faj.v29.n6.67"
  ALMANAC = "https://stocktradersalmanac.com/Alert/20241223_1.aspx"

  ALL = [
    [:santa_claus, 1972, 1, ALMANAC, "calendar_months", false],
    [:january_barometer, 1972, 1, ALMANAC, "january_barometers", true],
    [:mondays, 1973, -1, CROSS, "weekdays", false],
    [:fridays, 1973, 1, CROSS, "weekdays", false],
    [:super_bowl, 1978, 1, "https://jasonzweig.com/super-bowl-indicator-the-secret-history/", "super_bowls", true],
    [:month_turns, 1988, 1, "https://doi.org/10.1093/rfs/1.4.403", "month_turns", false],
    [:holiday_eves, 1990, 1, "https://doi.org/10.1111/j.1540-6261.1990.tb03731.x", nil, false],
    [:above_average, 1992, 1, "https://doi.org/10.1111/j.1540-6261.1992.tb04681.x", "average_crosses", false],
    [:november_to_april, 2002, 1, "https://doi.org/10.1257/000282802762024683", "half_years", false]
  ].map { Pattern.new(*it) }.freeze
end
