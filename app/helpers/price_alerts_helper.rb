# frozen_string_literal: true

module PriceAlertsHelper
  SYMBOLS_IN_SUBJECT = 3

  def price_alert_condition(alert)
    t("price_alerts.condition.#{alert.direction}", price: instrument_price(alert.asset, alert.price))
  end

  def price_alert_status(alert)
    return t("price_alerts.reached") if alert.reached?

    alert.active? ? t("alerts.status.active") : t("alerts.status.paused")
  end

  # What a typed price is above or below.
  def price_alert_starting_point(live)
    price = instrument_price(live.asset, live.price)
    return t("price_alerts.starting_point.now", name: live.asset.processed_name, price: price) if live.moving?

    t("price_alerts.starting_point.close", name: live.asset.processed_name, price: price,
                                           date: l(live.date, format: :session))
  end

  # A number field shows nothing for a text, and 350.0 for 350.
  def price_alert_typed_price(alert)
    return if alert.price.nil?

    number_with_precision(alert.price, precision: 8, strip_insignificant_zeros: true, separator: ".", delimiter: "")
  end

  def price_alert_outcome(alert)
    t("price_alerts.outcome.#{alert.direction}", price: instrument_price(alert.asset, alert.reached_price))
  end

  # The source gives some prices 15 minutes late, so an email says when the price was made.
  def price_alert_moment(alert)
    return t("price_alerts.at_the_close", date: l(alert.reached_on, format: :session)) if alert.reached_at.nil?

    live_quote_time(alert.reached_at.in_time_zone(alert.reached_zone))
  end

  def price_alerts_subject(alerts)
    symbols = alerts.map { |alert| alert.asset.symbol }.uniq
    listed = "#{symbols.first(SYMBOLS_IN_SUBJECT).join(', ')}#{'…' if symbols.size > SYMBOLS_IN_SUBJECT}"
    t("price_alert_mailer.reached.subject", count: alerts.size, symbols: listed,
                                            outcome: price_alert_outcome(alerts.first))
  end
end
