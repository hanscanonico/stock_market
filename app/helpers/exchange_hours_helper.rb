# frozen_string_literal: true

module ExchangeHoursHelper
  # When an exchange trades again, in the time zone of French readers in French. Nothing during a usual session.
  def exchange_hours(session)
    return if session.nil?

    opening = session.holiday ? :opens : :opens_in
    [exchange_holiday(session), next_session_hours(session, opening: opening)].compact_blank.join(" ")
  end

  # In few words, for a place that already says which exchange.
  def next_session_hours(session, opening: :next)
    return if session.nil?

    closing = session.open? ? :closes_early_today : :closes_early
    [(session_time(session, opening, session.opens_at) unless session.open?),
     (session_time(session, closing, session.closes_at) if session.early_close?)].compact.join(" ")
  end

  private

  def exchange_holiday(session)
    return if session.holiday.nil?

    t("exchange_hours.closed", city: t("exchange_hours.cities.#{session.city}"),
                               date: l(session.holiday, format: t("exchange_hours.day")),
                               holiday: t("exchange_hours.holidays.#{session.holiday_name}"))
  end

  def session_time(session, event, time)
    local = time.in_time_zone(MarketCalendar::ZONES.fetch(I18n.locale == :fr ? :paris : session.city))
    clock = l(local, format: t("market_dates.hour_format"))
    t("exchange_hours.#{event}", city: t("exchange_hours.cities.#{session.city}"),
                                 date: l(local.to_date, format: t("exchange_hours.day")), clock: clock,
                                 time: t("exchange_hours.clocks.#{session.city}", time: clock))
  end
end
