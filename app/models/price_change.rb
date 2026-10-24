# frozen_string_literal: true

# A zero starting price yields 0%, not infinity, so display code never formats an infinite value.
class PriceChange
  attr_reader :first_price, :last_price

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
end
