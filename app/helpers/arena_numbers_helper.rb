# frozen_string_literal: true

# Every figure of the Arena, in the formats of the guides: "$1,250" and "+3.10%", or "1 250 $" and "+3,10 %".
module ArenaNumbersHelper
  def arena_return_class(value)
    rounded = arena_rounded(value)
    return "" if rounded.nil? || rounded.zero?

    rounded.negative? ? "text-error" : "text-success"
  end

  # Signed, so a gain reads as one without its colour.
  def arena_pct(value)
    arena_signed(value) { |rounded| arena_share(rounded, precision: 2) }
  end

  def arena_share(value, precision: 0)
    number_to_percentage(value, precision: precision, format: arena_number_format(:percent), **arena_separators)
  end

  # The gap between two returns, in percentage points.
  def arena_points(value)
    arena_signed(value) { |rounded| t("arena.points", value: arena_decimal(rounded, 2)) }
  end

  def arena_money(value, precision: 0)
    return "—" if value.nil?

    number_to_currency(value, precision: precision, format: arena_number_format(:currency), **arena_separators)
  end

  # A price in the currency of its asset.
  def arena_price(value, currency)
    format_asset_price(value, currency, format: arena_number_format(:currency), **arena_separators)
  end

  def arena_count(value) = number_with_delimiter(value, delimiter: arena_number_format(:delimiter))

  # A sentence that agrees with +count+ and writes it out as %{number}.
  def arena_counted(key, count, **) = t(key, count: count, number: arena_count(count), **)

  # Shares and the numbers of a rule, without needless zeros.
  def arena_quantity(value, precision: 4)
    arena_decimal(value, precision, strip_insignificant_zeros: true)
  end

  # In a table without currencies.
  def arena_bare_price(value) = arena_quantity(value, precision: value.abs < 1 ? sub_dollar_decimals(value) : 4)

  # An average place, such as "2.6".
  def arena_place(value) = arena_decimal(value, 1)

  private

  def arena_decimal(value, precision, **) = number_with_precision(value, precision: precision, **arena_separators, **)

  def arena_separators
    { separator: arena_number_format(:separator), delimiter: arena_number_format(:delimiter) }
  end

  def arena_number_format(part) = t("articles.data.format.#{part}")

  def arena_signed(value)
    rounded = arena_rounded(value)
    return "—" if rounded.nil?

    "#{'+' if rounded.positive?}#{yield rounded}"
  end

  # Adding 0 turns a negative zero into a plain one.
  def arena_rounded(value)
    value && (value.round(2) + 0)
  end
end
