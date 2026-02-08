# frozen_string_literal: true

class PriceStatsCalculator
  def self.call(stock_values)
    new(stock_values).call
  end

  def initialize(stock_values)
    @stock_values = stock_values
  end

  def call
    return nil unless @stock_values.size > 1

    first_price = @stock_values.first.close
    last_price = @stock_values.last.close
    price_change = last_price - first_price
    percent_change = first_price.zero? ? 0 : (price_change / first_price * 100)

    {
      first_price: first_price,
      last_price: last_price,
      price_change: price_change,
      percent_change: percent_change
    }
  end
end
