# frozen_string_literal: true

module PriceAlertsHelper
  SYMBOLS_IN_SUBJECT = 3

  # A level set while the price was under a dollar has four decimals, on either side of it.
  def price_alert_price(alert)
    whole_cents = alert.price == alert.price.round(2)
    instrument_price(alert.asset, alert.price, scale: whole_cents ? alert.price : alert.price % 1)
  end

  def price_alert_condition(alert)
    t("price_alerts.condition.#{alert.direction}", price: price_alert_price(alert))
  end

  # Nothing once the price has gone past it, which the next check announces.
  def price_alert_distance(alert, live)
    return if live.price.nil?

    points = alert.asset.rate?
    change = points ? alert.price - live.price : ((alert.price / live.price) - 1) * 100
    ahead = alert.rise? ? change.positive? : change.negative?
    t("price_alerts.distance", change: signed_change(change, points: points)) if ahead
  end

  def price_alert_status(alert)
    return t("price_alerts.reached") if alert.reached?

    alert.active? ? t("alerts.status.active") : t("alerts.status.paused")
  end

  # A number field shows nothing for a text, and 350.0 for 350.
  def price_alert_typed_price(alert)
    return if alert.price.nil?

    number_with_precision(alert.price, precision: 8, strip_insignificant_zeros: true, separator: ".", delimiter: "")
  end

  def price_alert_levels(live)
    live.price ? PriceAlerts::Levels.build(live, decimals: price_decimals(live.asset, live.price)) : []
  end

  def price_alert_closes_note(live, levels)
    t("price_alerts.levels.#{closes_key(live.asset)}") unless levels.all? { |level| level.kind == :step }
  end

  # Leads to the form it is on, without JavaScript too.
  def price_alert_level_link(live, level, price_alert)
    text = t("price_alerts.levels.text", name: price_alert_level_name(live.asset, level),
                                         price: instrument_price(live.asset, level.price, scale: live.price))
    form = if price_alert&.persisted?
             edit_price_alert_path(price_alert, price: level.price)
           else
             new_price_alert_path(asset_id: live.asset.id, price: level.price)
           end
    link_to text, form, class: "btn btn-outline btn-sm",
                        data: { turbo_frame: "price_alert_price_field", turbo_prefetch: false }
  end

  def price_alert_outcome(alert)
    t("price_alerts.outcome.#{alert.direction}", price: instrument_price(alert.asset, alert.reached_price))
  end

  # The source gives some prices 15 minutes late, so an email says when the price was made.
  def price_alert_moment(alert)
    return t("price_alerts.at_the_close", date: l(alert.reached_on, format: :session)) if alert.reached_at.nil?

    time = live_quote_time(alert.reached_at.in_time_zone(alert.reached_zone))
    return time if alert.price_at_check.nil?

    t("price_alerts.touched.#{alert.direction}", time: time, price: instrument_price(alert.asset, alert.price_at_check))
  end

  def price_alerts_subject(alerts)
    symbols = alerts.map { |alert| alert.asset.symbol }.uniq
    listed = "#{symbols.first(SYMBOLS_IN_SUBJECT).join(', ')}#{'…' if symbols.size > SYMBOLS_IN_SUBJECT}"
    t("price_alert_mailer.reached.subject", count: alerts.size, symbols: listed,
                                            outcome: price_alert_outcome(alerts.first))
  end

  private

  def price_alert_level_name(asset, level)
    return t("price_alerts.levels.#{level.kind}") unless level.kind == :step
    return signed_change(level.step, points: true) if asset.rate?

    number_to_percentage(level.step, precision: 0, format: level.step.positive? ? "+%n%" : "%n%")
  end
end
