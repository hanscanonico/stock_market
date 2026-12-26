# frozen_string_literal: true

# A zero starting price yields 0%, not infinity, so display code never formats an infinite value.
class PriceChange
  attr_reader :first_price, :last_price

  # Of each value of a line, in percent. A day without a value keeps its place.
  def self.series(values, from:)
    base = from.to_f
    return values.map { nil } if base.zero?

    changes = values.map { |value| value && (((value.to_f / base) - 1) * 100).round(2) }
    changes.map { |change| change && (change + 0.0) } # adding zero turns -0.0, which reads "-0%", into 0.0
  end

  def initialize(first_price:, last_price:)
    @first_price = first_price
    @last_price = last_price
  end

  def change
    last_price - first_price
  end

  def percent_change
    return 0 if first_price.zero?

    change / first_price * 100
  end

  # Between two rates as they are written, so that a reader can count it again.
  def points = last_price.round(2) - first_price.round(2)
end
