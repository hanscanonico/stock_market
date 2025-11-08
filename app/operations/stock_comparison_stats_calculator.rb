# frozen_string_literal: true

class StockComparisonStatsCalculator
  def initialize(main_stock_values:, comparison_stock_values:)
    @main_stock_values = main_stock_values
    @comparison_stock_values = comparison_stock_values
  end

  def call
    return nil unless valid?

    {
      main: main_stats,
      comparison: comparison_stats,
      difference: difference_stats
    }
  end

  private

  def valid?
    @main_stock_values.many? && @comparison_stock_values.many?
  end

  def main_stats
    first_price = @main_stock_values.first.close
    last_price = @main_stock_values.last.close
    change = last_price - first_price
    percent_change = (change / first_price * 100)

    {
      first_price: first_price,
      last_price: last_price,
      change: change,
      percent_change: percent_change
    }
  end

  def comparison_stats
    first_price = @comparison_stock_values.first.close
    last_price = @comparison_stock_values.last.close
    change = last_price - first_price
    percent_change = (change / first_price * 100)

    {
      first_price: first_price,
      last_price: last_price,
      change: change,
      percent_change: percent_change
    }
  end

  def difference_stats
    main_percent = main_stats[:percent_change]
    comp_percent = comparison_stats[:percent_change]
    main_last = main_stats[:last_price]
    comp_last = comparison_stats[:last_price]

    {
      performance: main_percent - comp_percent,
      price: main_last - comp_last
    }
  end
end
