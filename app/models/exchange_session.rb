# frozen_string_literal: true

# A regular session of an exchange. Each exchange has its class, with the days off of its published calendar.
class ExchangeSession
  attr_reader :date, :holiday

  class << self
    # By the zone of its quotes: the VIX is on Chicago's. Futures share New York's zone and not its hours.
    def exchange_of(asset, zone)
      return if asset.retired? || !asset.traded_on_an_exchange?

      [NewYorkSession, ParisSession].find { |exchange| exchange.zone.tzinfo.name == zone }
    end

    def zone = MarketCalendar::ZONES.fetch(self::CITY)

    # The one under way or the next one, with the +holiday+ to wait for until then. Nil past the known calendar.
    def current_or_next(now = Time.current)
      today = now.in_time_zone(zone).to_date
      date = (today..self::LAST_KNOWN_DAY).find { |day| trading_day?(day) && new(day).closes_at > now }
      new(date, holiday: (today...date).find { |day| self::HOLIDAYS.key?(day) }) if date
    end

    # None past the known calendar.
    def trading_days(days) = days.select { |day| day <= self::LAST_KNOWN_DAY && trading_day?(day) }

    # Whether the close of +day+ was the last one up to +last_day+, on both exchanges.
    def last_close?(day, last_day)
      (day.next_day..last_day).none? { |later| [NewYorkSession, ParisSession].any? { it.trading_day?(later) } }
    end

    # True of a weekday past the known calendar.
    def trading_day?(day) = day.on_weekday? && !self::HOLIDAYS.key?(day)

    # +day+ itself or one before it.
    def last_trading_day(day)
      day -= 1 until trading_day?(day)
      day
    end

    private

    def by_date(names) = names.flat_map { |name, dates| days(dates).map { |date| [date, name] } }.to_h.freeze
    def days(dates) = dates.map { |date| Date.iso8601(date) }.freeze
  end

  def initialize(date, holiday: nil)
    @date = date
    @holiday = holiday
  end

  def city = self.class::CITY
  def opens_at = at(TradingHours::HOURS.fetch(city).first)
  def closes_at = at(early_close? ? self.class::EARLY_CLOSE : TradingHours::HOURS.fetch(city).last)
  def early_close? = self.class::EARLY_CLOSES.include?(date)
  def open?(now = Time.current) = now >= opens_at && now < closes_at
  def holiday_name = self.class::HOLIDAYS[holiday]

  private

  def at(hour) = self.class.zone.parse("#{date} #{hour}")
end
