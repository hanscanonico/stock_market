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
    grouped_percent(value, precision: precision)
  end

  # The gap between two returns, in percentage points.
  def arena_points(value)
    arena_signed(value) { |rounded| t("arena.points", value: arena_decimal(rounded, 2)) }
  end

  def arena_money(value, precision: 0)
    return "—" if value.nil?

    number_to_currency(value, precision: precision)
  end

  # To the dollar, signed: "+$9,514" and "-$1,932", or "+9 514 $".
  def arena_signed_money(value)
    rounded = value&.round
    return "—" if rounded.nil?

    "#{'+' if rounded.positive?}#{number_to_currency(rounded, precision: 0)}"
  end

  def arena_count(value) = number_with_delimiter(value)

  # A sentence that agrees with +count+ and writes it out as %{number}.
  def arena_counted(key, count, **) = t(key, count: count, number: arena_count(count), **)

  # Shares and the numbers of a rule, without needless zeros.
  def arena_quantity(value, precision: 4)
    arena_decimal(value, precision, strip_insignificant_zeros: true)
  end

  # In a table without currencies.
  def arena_bare_price(value) = arena_quantity(value, precision: SmallNumber.decimals(value))

  # An average place, such as "2.6".
  def arena_place(value) = arena_decimal(value, 1)

  private

  # A gap to a tenth of a point. French puts "point" in the singular under 2 ("1,8 point"), which the app's I18n has no
  # rule for.
  def arena_tenths_points(value)
    t("arena.tenths_points", count: value.abs.round(1) < 2 ? 1 : 2, value: arena_decimal(value.round(1), 1))
  end

  def arena_decimal(value, precision, **) = grouped_number(value, precision: precision, **)

  def arena_signed(value)
    rounded = arena_rounded(value)
    return "—" if rounded.nil?

    "#{'+' if rounded.positive?}#{yield rounded}"
  end

  # Adding 0 turns a negative zero into a plain one.
  def arena_rounded(value, precision: 2)
    value && (value.round(precision) + 0)
  end
end
