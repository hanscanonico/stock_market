# frozen_string_literal: true

module PriceAlertExamplesHelper
  NO_CENTS = /[.,]00(?!\d)/

  def price_alert_example_title(example)
    symbol = example.asset.symbol
    name = Arena::Example::ASSETS.include?(symbol) ? arena_asset_label(symbol) : symbol
    t("price_alerts.example.title", name: name, date: price_alert_example_day(example.start.date))
  end

  # A visitor sees what an alert does before the form asks for an account.
  def asset_alert_path(show)
    return "#price-alert" if !user_signed_in? && show.alert_example

    new_price_alert_path(asset_id: show.asset.id)
  end

  # Without its name for an index, a currency or a commodity, which can need an article.
  def price_alert_offer_title(asset)
    return t("price_alerts.offer.title.unnamed") unless %w[stock etf crypto].include?(asset.category)

    known = Arena::Example::ASSETS.include?(asset.symbol)
    name = known ? t("arena.examples.assets.#{asset.symbol.downcase}.in_text") : asset.common_name
    t("price_alerts.offer.title.named", name: name)
  end

  # In the order that price_alert_example_controller.js reads them.
  def price_alert_example_levels(example)
    example.levels.map { |level| [level.down, level.across, *price_alert_example_words(example, level)] }
  end

  def price_alert_example_words(example, level)
    price = instrument_price(example.asset, level.price, scale: example.finish.close).sub(NO_CENTS, "")
    return [price, t("price_alerts.example.waiting")] unless level.date

    [price, t("price_alerts.example.email", date: price_alert_example_day(level.date))]
  end

  def price_alert_example_summary(example)
    first, last = [example.start, example.finish].map { |bar| instrument_price(example.asset, bar.close) }
    t("price_alerts.example.chart", name: example.asset.processed_name, first: first, last: last,
                                    start: price_alert_example_day(example.start.date),
                                    finish: price_alert_example_day(example.finish.date))
  end

  def price_alert_example_day(date) = l(date, format: t("price_alerts.example.day"))
end
