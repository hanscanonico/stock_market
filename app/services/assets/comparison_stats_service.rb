# frozen_string_literal: true

module Assets
  class ComparisonStatsService
    include Callable

    def initialize(main_asset_values:, comparison_asset_values:)
      @main_asset_values = main_asset_values
      @comparison_asset_values = comparison_asset_values
    end

    def call
      return nil unless valid?

      first_date, last_date = find_common_date_range
      return nil unless first_date && last_date

      first_prices = prices_for_date(first_date)
      last_prices = prices_for_date(last_date)
      return nil unless first_prices && last_prices

      {
        period: { from: first_date, to: last_date },
        main: calculate_price_stats(first_prices[:main], last_prices[:main]),
        comparison: calculate_price_stats(first_prices[:comparison], last_prices[:comparison]),
        difference: difference_stats(first_prices, last_prices)
      }
    end

    private

    def valid?
      @main_asset_values.many? && @comparison_asset_values.many?
    end

    def find_common_date_range
      main_dates = @main_asset_values.to_set(&:date)
      comparison_dates = @comparison_asset_values.to_set(&:date)
      common_dates = main_dates & comparison_dates

      return [nil, nil] if common_dates.empty?

      common_dates.minmax
    end

    def prices_for_date(date)
      @main_by_date ||= @main_asset_values.index_by(&:date)
      @comparison_by_date ||= @comparison_asset_values.index_by(&:date)

      main_value = @main_by_date[date]
      comparison_value = @comparison_by_date[date]

      return nil unless main_value && comparison_value

      {
        main: main_value.close,
        comparison: comparison_value.close
      }
    end

    def calculate_price_stats(first_price, last_price)
      price_change = PriceChange.new(first_price: first_price, last_price: last_price)

      {
        first_price: first_price,
        last_price: last_price,
        change: price_change.change,
        percent_change: price_change.percent_change
      }
    end

    def difference_stats(first_prices, last_prices)
      main_stats_data = calculate_price_stats(first_prices[:main], last_prices[:main])
      comparison_stats_data = calculate_price_stats(first_prices[:comparison], last_prices[:comparison])

      {
        performance: main_stats_data[:percent_change] - comparison_stats_data[:percent_change],
        price: main_stats_data[:last_price] - comparison_stats_data[:last_price]
      }
    end
  end
end
