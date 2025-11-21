# frozen_string_literal: true

class StockComparisonStatsCalculator
  def initialize(main_stock_values:, comparison_stock_values:)
    @main_stock_values = main_stock_values
    @comparison_stock_values = comparison_stock_values
  end

  def call
    return nil unless valid?

    aligned_data = align_data
    return nil if aligned_data.empty?

    {
      main: main_stats(aligned_data),
      comparison: comparison_stats(aligned_data),
      difference: difference_stats(aligned_data)
    }
  end

  private

  def valid?
    @main_stock_values.many? && @comparison_stock_values.many?
  end

  def align_data
    comparison_by_date = @comparison_stock_values.index_by(&:date)
    @main_stock_values.filter_map do |main_value|
      comparison_value = comparison_by_date[main_value.date]
      next unless comparison_value

      {
        date: main_value.date,
        main_close: main_value.close,
        comparison_close: comparison_value.close
      }
    end
  end

  def main_stats(aligned_data)
    first_price = aligned_data.first[:main_close]
    last_price = aligned_data.last[:main_close]
    change = last_price - first_price
    percent_change = (change / first_price * 100)

    {
      first_price: first_price,
      last_price: last_price,
      change: change,
      percent_change: percent_change
    }
  end

  def comparison_stats(aligned_data)
    first_price = aligned_data.first[:comparison_close]
    last_price = aligned_data.last[:comparison_close]
    change = last_price - first_price
    percent_change = (change / first_price * 100)

    {
      first_price: first_price,
      last_price: last_price,
      change: change,
      percent_change: percent_change
    }
  end

  def difference_stats(aligned_data)
    main_stats_data = main_stats(aligned_data)
    comparison_stats_data = comparison_stats(aligned_data)

    {
      performance: main_stats_data[:percent_change] - comparison_stats_data[:percent_change],
      price: main_stats_data[:last_price] - comparison_stats_data[:last_price]
    }
  end
end
