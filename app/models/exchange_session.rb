# frozen_string_literal: true

# A regular session of an exchange. Each exchange has its class, with the days off of its published calendar.
class ExchangeSession
  attr_reader :date, :holiday

  class << self
    # Nil if the closing days of the asset's market aren't known here. +zone+ is that of its quotes.
    def exchange_of(asset, zone)
      exchange = [NewYorkSession, ParisSession].find { |known| known.zone.tzinfo.name == zone }
      exchange if exchange && (asset.traded_by_ticker? || exchange::INDEXES.include?(asset.symbol))
    end

    def zone = MarketCalendar::ZONES.fetch(self::CITY)

    # The one under way or the next one, with the +holiday+ to wait for until then. Nil past the known calendar.
    def current_or_next(now = Time.current)
      today = now.in_time_zone(zone).to_date
      date = (today..self::LAST_KNOWN_DAY).find { |day| trading_day?(day) && new(day).closes_at > now }
      new(date, holiday: (today...date).find { |day| self::HOLIDAYS.key?(day) }) if date
    end

    private

    def trading_day?(day) = day.on_weekday? && !self::HOLIDAYS.key?(day)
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
