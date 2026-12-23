# frozen_string_literal: true

module MarketDatesHelper
  def next_market_date(event)
    day = { event: t("market_dates.events.#{event.kind}"), date: l(event.date, format: :session) }
    return t("market_dates.next.day", **day) if event.starts_at.nil?

    t("market_dates.next.hour", **day, new_york: market_hour(event, :new_york), paris: market_hour(event, :paris))
  end

  def market_hour(event, city)
    return event.expires_in?(city) ? t("market_dates.all_day") : "—" if event.starts_at.nil?

    l(event.starts_at.in_time_zone(MarketCalendar::ZONES[city]), format: t("market_dates.hour_format"))
  end
end
