# frozen_string_literal: true

module CurrentMarketsHelper
  def current_market_name(asset)
    t("markets.names").merge(t("current_markets.names")).fetch(asset.symbol.to_sym)
  end

  # When New York trades again, on the clock of the readers of each language. Nothing during a usual session.
  def new_york_hours(session)
    return if session.nil?

    closing = session.open? ? :closes_early_today : :closes_early
    [(new_york_holiday(session) if session.holiday), (new_york_time(:opens, session.opens_at) unless session.open?),
     (new_york_time(closing, session.closes_at) if session.early_close?)].compact.join(" ")
  end

  private

  def new_york_holiday(session)
    t("current_markets.new_york.closed", date: l(session.holiday, format: t("current_markets.new_york.day")),
                                         holiday: t("current_markets.new_york.holidays.#{session.holiday_name}"))
  end

  def new_york_time(event, time)
    local = time.in_time_zone(MarketCalendar::ZONES.fetch(I18n.locale == :fr ? :paris : :new_york))
    t("current_markets.new_york.#{event}", date: l(local.to_date, format: t("current_markets.new_york.day")),
                                           time: l(local, format: t("market_dates.hour_format")))
  end
end
