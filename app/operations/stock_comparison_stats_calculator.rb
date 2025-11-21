# frozen_string_literal: true

class StockComparisonStatsCalculator
  def initialize(main_stock_values:, comparison_stock_values:)
    @main_stock_values = main_stock_values
    @comparison_stock_values = comparison_stock_values
  end

  def call
    return nil unless valid?

    first_date, last_date = find_common_date_range
    return nil unless first_date && last_date

    first_prices = prices_for_date(first_date)
    last_prices = prices_for_date(last_date)
    return nil unless first_prices && last_prices

    {
      main: main_stats(first_prices[:main], last_prices[:main]),
      comparison: comparison_stats(first_prices[:comparison], last_prices[:comparison]),
      difference: difference_stats(first_prices, last_prices)
    }
  end

  private

  def valid?
    @main_stock_values.many? && @comparison_stock_values.many?
  end

  def find_common_date_range
    main_dates = @main_stock_values.to_set(&:date)
    comparison_dates = @comparison_stock_values.to_set(&:date)
    common_dates = main_dates & comparison_dates

    return [nil, nil] if common_dates.empty?

    common_dates.minmax
  end

  def prices_for_date(date)
    @main_by_date ||= @main_stock_values.index_by(&:date)
    @comparison_by_date ||= @comparison_stock_values.index_by(&:date)

    main_value = @main_by_date[date]
    comparison_value = @comparison_by_date[date]

    return nil unless main_value && comparison_value

    {
      main: main_value.close,
      comparison: comparison_value.close
    }
  end

  def main_stats(first_price, last_price)
    change = last_price - first_price
    percent_change = (change / first_price * 100)

    {
      first_price: first_price,
      last_price: last_price,
      change: change,
      percent_change: percent_change
    }
  end

  def comparison_stats(first_price, last_price)
    change = last_price - first_price
    percent_change = (change / first_price * 100)

    {
      first_price: first_price,
      last_price: last_price,
      change: change,
      percent_change: percent_change
    }
  end

  def difference_stats(first_prices, last_prices)
    main_stats_data = main_stats(first_prices[:main], last_prices[:main])
    comparison_stats_data = comparison_stats(first_prices[:comparison], last_prices[:comparison])

    {
      performance: main_stats_data[:percent_change] - comparison_stats_data[:percent_change],
      price: main_stats_data[:last_price] - comparison_stats_data[:last_price]
    }
  end
end
