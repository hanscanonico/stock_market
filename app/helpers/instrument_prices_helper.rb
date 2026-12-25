# frozen_string_literal: true

# Writes each kind of instrument in its own unit: rates in percent, indexes in points, pairs down to the pip.
module InstrumentPricesHelper
  PAIR_PRECISION = 4
  # Units too small for four decimals: their pip is the second one.
  SMALL_UNIT_PRECISION = { "JPY" => 2, "KRW" => 2 }.freeze
  DIRECTIONS = { 1 => "positive", 0 => "unchanged", -1 => "negative" }.freeze

  # +scale+ sets the decimals in place of the value.
  def instrument_price(asset, value, currency: asset.currency, scale: value)
    return "—" if value.nil?
    return pair_price(value, currency) if asset.category == "foreign_exchange"
    return format_asset_price(value, currency, scale: scale) unless currency == asset.currency

    case asset.category
    when "interest_rate" then number_to_percentage(value, precision: 2)
    when "index" then grouped_number(value)
    else format_asset_price(value, currency, scale: scale)
    end
  end

  # Those that instrument_price shows.
  def price_decimals(asset, value)
    return pair_precision(asset.currency) if asset.category == "foreign_exchange"
    return 2 if asset.rate? || asset.category == "index" || value.abs >= 1

    SmallNumber.decimals(value)
  end

  # "+$3.25 (+0.95%)". The change of a rate is in points already, which say it all.
  def price_move(asset, change, amount:, price:, currency: asset.currency)
    written = signed_change(change, points: asset.rate?)
    return written if asset.rate? || amount.nil?

    # With the decimals of the price it moved, or four for less than a cent.
    under_a_cent = amount.nonzero? && amount.abs < 0.01
    moved = instrument_price(asset, amount, currency: currency, scale: under_a_cent ? [price.abs, 0.1].min : price)
    return "#{'+' if amount.positive?}#{moved} (#{written})" if moved.match?(/[1-9]/)

    # Four digits of a price can't hold a move of a hundredth of a percent.
    change_direction(change) == "unchanged" ? "#{moved} (#{written})" : written
  end

  # Dividends and splits lower the past closes of a share: its lowest isn't the one that other sites give.
  def closes_key(asset) = asset.traded_by_ticker? ? "adjusted_closes" : "closes"

  def signed_change(change, points: false)
    change = change.round(2)
    signed(change) do |value|
      points ? t("instrument_prices.points", value: grouped_number(value)) : grouped_percent(value)
    end
  end

  # A change that rounds to zero has no direction.
  def change_direction(change) = DIRECTIONS.fetch(change.round(2) <=> 0)

  def change_arrow(change) = { "positive" => "▲", "negative" => "▼" }[change_direction(change)]

  # With the decimals it comes with.
  def signed_percent(change)
    signed(change) { |value| t("number.percentage.format.format").sub("%n", number_with_delimiter(value)) }
  end

  def year_range_gap(asset, range)
    return t("instrument_prices.points", value: grouped_number(range.below_high)) if asset.rate?

    number_to_percentage(range.percent_below_high, precision: 2)
  end

  def pair_precision(currency) = SMALL_UNIT_PRECISION.fetch(currency, PAIR_PRECISION)

  private

  # A fall that rounds to zero stays a negative zero, which prints as "-0.0".
  def signed(change) = "#{'+' if change.positive?}#{yield change.zero? ? change.abs : change}"

  def pair_price(value, currency)
    number_to_currency(value, unit: currency_unit(currency), precision: pair_precision(currency))
  end
end
