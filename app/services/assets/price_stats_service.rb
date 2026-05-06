# frozen_string_literal: true

module Assets
  class PriceStatsService
    include Callable

    def initialize(asset_values)
      @asset_values = asset_values
    end

    def call
      return nil unless @asset_values.size > 1

      first_price = @asset_values.first.close
      last_price = @asset_values.last.close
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
end
