# frozen_string_literal: true

class StockCacheUpdater
  def self.call(stock)
    new(stock).call
  end

  def initialize(stock)
    @stock = stock
  end

  def call
    latest_value = @stock.stock_values.order(date: :desc).first

    if latest_value
      @stock.update_columns(
        current_price: latest_value.close,
        current_price_date: latest_value.date,
        daily_change_percent: latest_value.daily_return
      )
    else
      @stock.update_columns(
        current_price: nil,
        current_price_date: nil,
        daily_change_percent: nil
      )
    end
  end
end
