# frozen_string_literal: true

module MarketDates
  # The dates in the iCalendar format (RFC 5545), for calendar apps to import or follow.
  class CalendarFileService
    include Callable

    LINE_BYTES = 75
    UTC_TIME = "%Y%m%dT%H%M%SZ"
    DECISION_LENGTH = "PT30M" # until the press conference of either bank
    EXCHANGES = [NewYorkSession, ParisSession].freeze

    def initialize(locale:)
      @locale = locale
    end

    # From last year on, so that a date stays in the calendar of a follower once it has passed.
    def call
      from = Date.current.last_year.beginning_of_year
      lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//VantageLedger//Market dates//EN",
               "X-WR-CALNAME:#{text('file.name')}", "REFRESH-INTERVAL;VALUE=DURATION:P1D", "X-PUBLISHED-TTL:P1D",
               *MarketCalendar.since(from).flat_map { |event| event_lines(event) },
               *closing_days(from).flat_map { |exchange, date, holiday| closing_lines(exchange, date, holiday) },
               "END:VCALENDAR"]
      lines.map { |line| "#{fold(line)}\r\n" }.join
    end

    private

    # Not in MarketCalendar, which /market-dates lists.
    def closing_days(from)
      EXCHANGES.flat_map do |exchange|
        exchange::HOLIDAYS.filter_map { |date, holiday| [exchange, date, holiday] if date >= from }
      end
    end

    def closing_lines(exchange, date, holiday)
      url = SeoHelper::SITE_URL + LocalizedPath.for("/stock-market-holidays", @locale)
      city = I18n.t("exchange_hours.cities.#{exchange::CITY}", locale: @locale)
      name = I18n.t("market_holidays.names.#{holiday}", locale: @locale)
      ["BEGIN:VEVENT", "UID:closed-#{exchange::CITY.to_s.dasherize}-#{date.iso8601}@vantage-ledger.com",
       "DTSTAMP:#{Date.current.beginning_of_day.utc.strftime(UTC_TIME)}",
       "DTSTART;VALUE=DATE:#{date.strftime('%Y%m%d')}", "SUMMARY:#{text('events.closed', city: city, holiday: name)}",
       "DESCRIPTION:#{text('file.closed', url: url)}", "URL:#{url}", "TRANSP:TRANSPARENT", "END:VEVENT"]
    end

    def event_lines(event)
      url = SeoHelper::SITE_URL + LocalizedPath.for(event.page, @locale)
      ["BEGIN:VEVENT", "UID:#{event.kind}-#{event.date.iso8601}@vantage-ledger.com",
       "DTSTAMP:#{Date.current.beginning_of_day.utc.strftime(UTC_TIME)}", *time(event),
       "SUMMARY:#{text("events.#{event.kind}")}", "DESCRIPTION:#{text('file.past', url: url)}", "URL:#{url}",
       "TRANSP:TRANSPARENT", "END:VEVENT"]
    end

    def time(event)
      return "DTSTART;VALUE=DATE:#{event.date.strftime('%Y%m%d')}" if event.starts_at.nil?

      ["DTSTART:#{event.starts_at.utc.strftime(UTC_TIME)}", "DURATION:#{DECISION_LENGTH}"]
    end

    def text(key, **)
      I18n.t("market_dates.#{key}", locale: @locale, **).gsub(/[\\,;]/) { |sign| "\\#{sign}" }
    end

    # A line holds 75 bytes at most: the rest goes on the next one, after a space.
    def fold(line)
      line.each_char.with_object([+""]) do |char, parts|
        parts << +" " if parts.last.bytesize + char.bytesize > LINE_BYTES
        parts.last << char
      end.join("\r\n")
    end
  end
end
