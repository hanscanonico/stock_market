# frozen_string_literal: true

module Assets
  # A price as it is stored: four decimals from one unit up, six significant digits below, where four would hide
  # whole days of a coin at $0.003. The source's own closes are noise past that (ADR 0009).
  class PriceType < ActiveRecord::Type::Decimal
    DECIMALS = 4
    SMALL_PRICE_DIGITS = 6

    def self.round(price) = price.round(decimals(price))
    def self.decimals(price) = price.abs < 1 ? SMALL_PRICE_DIGITS - price.exponent : DECIMALS

    def cast(value)
      price = super
      price&.finite? ? self.class.round(price) : price
    end

    # Rounded when it was written: a screen reads hundreds of thousands of them.
    def deserialize(value) = value.is_a?(BigDecimal) ? value : super
  end
end
