# frozen_string_literal: true

# Writes each kind of instrument in its own unit: rates in percent, indexes in points, pairs down to the pip.
module InstrumentPricesHelper
  PAIR_PRECISION = 4
  # Units too small for four decimals: their pip is the second one.
  SMALL_UNIT_PRECISION = { "JPY" => 2, "KRW" => 2 }.freeze
  DIRECTIONS = { 1 => "positive", 0 => "unchanged", -1 => "negative" }.freeze

  def instrument_price(asset, value, currency: asset.currency)
    return "—" if value.nil?
    return pair_price(value, currency) if asset.category == "foreign_exchange"
    return format_asset_price(value, currency) unless currency == asset.currency

    case asset.category
    when "interest_rate" then number_to_percentage(value, precision: 2)
    when "index" then number_with_precision(value, precision: 2, delimiter: ",")
    else format_asset_price(value, currency)
    end
  end

  def instrument_price_change(asset, value, currency: asset.currency)
    asset.rate? ? signed_change(value, points: true) : instrument_price(asset, value, currency: currency)
  end

  def signed_change(change, points: false)
    change = change.round(2)
    written = change.zero? ? "0.00" : format("%+.2f", change)
    points ? t("instrument_prices.points", value: written) : "#{written}%"
  end

  # A change that rounds to zero has no direction.
  def change_direction(change) = DIRECTIONS.fetch(change.round(2) <=> 0)

  # Each kind of instrument has its own number of decimals: a change written with zeros alone has no direction.
  def price_change_dd(asset, change, currency:)
    written = instrument_price_change(asset, change, currency: currency)
    tag.dd(written, class: DIRECTIONS.fetch(written.match?(/[1-9]/) ? change <=> 0 : 0))
  end

  def change_arrow(change) = { "positive" => "▲", "negative" => "▼" }[change_direction(change)]

  def rate_change_since(change, date)
    t("instrument_prices.comparison.since", change: signed_change(change, points: true),
                                            date: l(date, format: :session))
  end

  # A fall that rounds to zero stays a negative zero, which prints as "-0.0".
  def signed_percent(change)
    "#{'+' if change >= 0}#{change.zero? ? change.abs : change}%"
  end

  def year_range_closes_key(asset) = asset.traded_by_ticker? ? :adjusted_closes : :closes

  def year_range_gap(asset, range)
    return t("instrument_prices.points", value: format("%.2f", range.below_high)) if asset.rate?

    number_to_percentage(range.percent_below_high, precision: 2)
  end

  def pair_precision(currency) = SMALL_UNIT_PRECISION.fetch(currency, PAIR_PRECISION)

  private

  def pair_price(value, currency)
    number_to_currency(value, unit: currency_unit(currency), precision: pair_precision(currency))
  end
end
