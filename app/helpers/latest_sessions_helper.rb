# frozen_string_literal: true

module LatestSessionsHelper
  NEW_YORK_INDEXES = %w[^GSPC ^NDX].freeze

  def session_day(market, session)
    date = l(session.date, format: t("bear_markets.date"))
    NEW_YORK_INDEXES.include?(market.symbol) ? link_to(date, market_day_address(session.date)) : date
  end

  def latest_session_text(market)
    session = market.last
    t("latest_sessions.last.#{session_direction(session)}_html",
      count: market.run, date: l(session.date, format: :session), close: session_close(market, session.close),
      change: article_gap(session.change.abs, signed: false, precision: 2))
  end

  def session_record_text(market)
    return t("latest_sessions.at_record") if market.at_record?

    date = l(market.record_on, format: :session)
    return t("latest_sessions.equals_record", date: date) if market.equals_record?

    t("latest_sessions.below_record", gap: article_gap(market.below_record.abs, signed: false), date: date)
  end

  def session_comparisons(market, session)
    direction = session_direction(session)
    [
      session_since(market, "move.#{direction}", session.move_since),
      session_since(market, "close.#{direction}", session.close_since)
    ].compact.presence || ["—"]
  end

  def session_close(market, close)
    return article_money(close, market.currency) if market.currency

    t("milestones.points", level: article_number(close, precision: 0))
  end

  private

  def session_direction(session)
    { 1 => "rise", 0 => "flat", -1 => "fall" }.fetch(session.change <=> 0)
  end

  def session_since(market, key, date)
    return if date.nil?
    return t("latest_sessions.#{key}.ever", year: market.first_date.year) if date == :ever

    t("latest_sessions.#{key}.since", date: l(date, format: t("bear_markets.date")).tr(" ", "\u00a0"))
  end
end
