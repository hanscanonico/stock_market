# frozen_string_literal: true

module Charts
  class DataBuilderService
    include Callable
    include ChartDatasetHelper

    def initialize(asset:, asset_values:, comparison_asset: nil, comparison_asset_values: nil)
      @asset = asset
      @asset_values = asset_values
      @comparison_asset = comparison_asset
      @comparison_asset_values = comparison_asset_values
    end

    def call
      if @comparison_asset && @comparison_asset_values.present?
        build_comparison_chart_data
      else
        build_single_asset_chart_data
      end
    end

    private

    def build_comparison_chart_data
      filtered_data = filter_to_common_dates
      labels = filtered_data[:dates].map { |date| date.strftime("%Y-%m-%d") }

      datasets = [
        build_dataset(label: @asset.processed_name, data: comparable(filtered_data[:main_prices]), type: :main),
        build_dataset(label: @comparison_asset.processed_name, data: comparable(filtered_data[:comparison_prices]),
                      type: :comparison)
      ]

      { labels: labels, datasets: datasets }
    end

    def build_single_asset_chart_data
      labels = @asset_values.map { |v| v.date.strftime("%Y-%m-%d") }
      prices = @asset_values.map(&:close)

      border_color = trend_color(prices)
      datasets = [
        build_dataset(label: @asset.processed_name, data: prices, border_color: border_color)
      ]

      { labels: labels, datasets: datasets }
    end

    def trend_color(prices)
      return nil unless prices.size >= 2 && prices.first && prices.last

      Charts::OptionsBuilderService.trend_colors(prices.last >= prices.first)[:border]
    end

    # Two rates already share a unit, and a rate that starts near zero would grow by thousands of percent.
    def comparable(prices)
      @asset.rate? && @comparison_asset.rate? ? prices : normalize_to_percent(prices)
    end

    def normalize_to_percent(prices)
      first_price = prices.first
      return prices.map { nil } if first_price.nil? || first_price.zero?

      changes = prices.map { |price| ((price.to_f / first_price) - 1) * 100 }
      changes.map { |change| change.round(2) + 0.0 } # adding zero turns -0.0, which reads "-0%", into 0.0
    end

    def filter_to_common_dates
      main_by_date = @asset_values.index_by(&:date)
      comparison_by_date = @comparison_asset_values.index_by(&:date)

      common_dates = main_by_date.keys & comparison_by_date.keys
      common_dates = common_dates.sort

      {
        dates: common_dates,
        main_prices: common_dates.map { |date| main_by_date[date].close },
        comparison_prices: common_dates.map { |date| comparison_by_date[date].close }
      }
    end
  end
end
