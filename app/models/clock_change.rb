# frozen_string_literal: true

# A Sunday when a city changes its clocks, from the time zone database: forward in spring, back in fall.
ClockChange = Data.define(:date, :season) do
  def self.in(city, years)
    MarketCalendar::ZONES.fetch(city).tzinfo.transitions_up_to(Time.utc(years.end + 1), Time.utc(years.begin))
                         .map do |transition|
      new(date: transition.at.to_time.utc.to_date, season: transition.offset.dst? ? :spring : :fall)
    end
  end
end
