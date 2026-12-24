# frozen_string_literal: true

# A regular session of the New York exchanges, from the calendar on nyse.com/trade/hours-calendars.
class NewYorkSession
  HOLIDAYS = {
    new_year: %w[2027-01-01], martin_luther_king: %w[2027-01-18 2028-01-17], presidents: %w[2027-02-15 2028-02-21],
    good_friday: %w[2027-03-26 2028-04-14], memorial: %w[2027-05-31 2028-05-29], juneteenth: %w[2027-06-18 2028-06-19],
    independence: %w[2027-07-05 2028-07-04], labor: %w[2027-09-06 2028-09-04], thanksgiving: %w[2027-11-25 2028-11-23],
    christmas: %w[2026-12-25 2027-12-24 2028-12-25]
  }.flat_map { |name, dates| dates.map { |date| [Date.iso8601(date), name] } }.to_h.freeze
  EARLY_CLOSES = %w[2026-12-24 2027-11-26 2028-07-03 2028-11-24].map { |date| Date.iso8601(date) }.freeze
  EARLY_CLOSE = "13:00"
  LAST_KNOWN_DAY = Date.new(2028, 12, 31)
  ZONE = MarketCalendar::ZONES.fetch(:new_york)

  attr_reader :date, :holiday

  # The one under way or the next one, with the +holiday+ to wait for until then. Nil past the known calendar.
  def self.current_or_next(now = Time.current)
    today = now.in_time_zone(ZONE).to_date
    date = (today..LAST_KNOWN_DAY).find { |day| day.on_weekday? && !HOLIDAYS.key?(day) && new(day).closes_at > now }
    new(date, holiday: (today...date).find { |day| HOLIDAYS.key?(day) }) if date
  end

  def initialize(date, holiday: nil)
    @date = date
    @holiday = holiday
  end

  def opens_at = at(TradingHours::HOURS.fetch(:new_york).first)
  def closes_at = at(early_close? ? EARLY_CLOSE : TradingHours::HOURS.fetch(:new_york).last)
  def early_close? = EARLY_CLOSES.include?(date)
  def open?(now = Time.current) = now >= opens_at && now < closes_at
  def holiday_name = HOLIDAYS[holiday]

  private

  def at(hour) = ZONE.parse("#{date} #{hour}")
end
