# frozen_string_literal: true

module MarketDates
  # The dates in the iCalendar format (RFC 5545), for calendar apps to import or follow.
  class CalendarFileService
    include Callable

    LINE_BYTES = 75
    UTC_TIME = "%Y%m%dT%H%M%SZ"
    DECISION_LENGTH = "PT30M" # until the press conference of either bank

    def initialize(locale:)
      @locale = locale
    end

    # From last year on, so that a date stays in the calendar of a follower once it has passed.
    def call
      events = MarketCalendar.since(Date.current.last_year.beginning_of_year)
      lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//VantageLedger//Market dates//EN",
               "X-WR-CALNAME:#{text('file.name')}", "REFRESH-INTERVAL;VALUE=DURATION:P1D", "X-PUBLISHED-TTL:P1D",
               *events.flat_map { |event| event_lines(event) }, "END:VCALENDAR"]
      lines.map { |line| "#{fold(line)}\r\n" }.join
    end

    private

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
