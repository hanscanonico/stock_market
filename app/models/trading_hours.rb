# frozen_string_literal: true

# When the exchanges of New York and Paris open and close, as read on a clock of the other city.
module TradingHours
  HOURS = { new_york: %w[09:30 16:00], paris: %w[09:00 17:30] }.freeze

  # The days when only one of the two cities has changed its clocks.
  def self.gaps(years)
    changes = HOURS.keys.flat_map { |city| ClockChange.in(city, years) }
    changes.group_by { |change| [change.date.year, change.season] }.values.map do |pair|
      first, last = pair.map(&:date).minmax
      first..(last - 1)
    end
  end

  def self.seen_from(other_city, city, date)
    HOURS.fetch(city).map do |hour|
      MarketCalendar::ZONES.fetch(city).parse("#{date} #{hour}").in_time_zone(MarketCalendar::ZONES.fetch(other_city))
    end
  end
end
