# frozen_string_literal: true

module NewYorkHoursHelper
  # When New York trades again, on the clock of the readers of each language. Nothing during a usual session.
  def new_york_hours(session)
    return if session.nil?

    [new_york_holiday(session), next_session_hours(session, named: session.holiday.nil?)].compact_blank.join(" ")
  end

  # Unless +named+, the city stands beside it.
  def next_session_hours(session, named: false)
    return if session.nil?

    closing = session.open? ? :closes_early_today : :closes_early
    [(new_york_time(named ? :opens_in_new_york : :opens, session.opens_at) unless session.open?),
     (new_york_time(closing, session.closes_at) if session.early_close?)].compact.join(" ")
  end

  private

  def new_york_holiday(session)
    return if session.holiday.nil?

    t("new_york_hours.closed", date: l(session.holiday, format: t("new_york_hours.day")),
                               holiday: t("new_york_hours.holidays.#{session.holiday_name}"))
  end

  def new_york_time(event, time)
    local = time.in_time_zone(MarketCalendar::ZONES.fetch(I18n.locale == :fr ? :paris : :new_york))
    t("new_york_hours.#{event}", date: l(local.to_date, format: t("new_york_hours.day")),
                                 time: l(local, format: t("market_dates.hour_format")))
  end
end
