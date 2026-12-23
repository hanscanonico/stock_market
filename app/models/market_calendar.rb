# frozen_string_literal: true

# The days known in advance when prices often move: decisions on interest rates and quarterly expiries.
module MarketCalendar
  ZONES = { new_york: ActiveSupport::TimeZone["America/New_York"],
            paris: ActiveSupport::TimeZone["Europe/Paris"] }.freeze

  # +starts_at+ is nil when the event has no hour of its own, +page+ is ours on the past ones.
  Event = Data.define(:kind, :date, :starts_at, :page) do
    def expires_in?(city) = [:expiry, :"expiry_#{city}"].include?(kind)
  end

  EXPIRY_MONTHS_AHEAD = 3

  class << self
    def since(date)
      events = decisions
      last_year = [Date.current >> EXPIRY_MONTHS_AHEAD, events.map(&:date).max].max.year
      (events + expiries(date.year..last_year)).select { |event| event.date >= date }.sort_by(&:date)
    end

    def decisions_known?(year)
      [FedMeetings::ALL, EcbMeetings::ALL].all? { |meetings| meetings.any? { |meeting| meeting.date.year == year } }
    end

    private

    def decisions
      FedMeetings::ALL.map { |meeting| decision(:fed, meeting.date, :new_york, "14:00") } +
        EcbMeetings::ALL.map { |meeting| decision(:ecb, meeting.date, :paris, "14:15") }
    end

    def decision(bank, date, city, hour)
      Event.new(kind: bank, date: date, starts_at: ZONES[city].parse("#{date} #{hour}"), page: "/#{bank}-decision-days")
    end

    def expiries(years)
      new_york, paris = [true, false].map { |juneteenth| QuarterlyExpiries.dates(years, juneteenth: juneteenth) }
      { expiry: new_york & paris, expiry_new_york: new_york - paris, expiry_paris: paris - new_york }
        .flat_map do |kind, dates|
          dates.map { |date| Event.new(kind: kind, date: date, starts_at: nil, page: "/triple-witching-days") }
        end
    end
  end
end
