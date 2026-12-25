# frozen_string_literal: true

module Investments
  class SimulationComparisonService
    include Callable
    include ChartDatasetHelper

    def initialize(main_result:, comparison_asset:, amount:, start_date:, end_date:, frequency:, current_price: nil)
      @main_result = main_result
      @comparison_asset = comparison_asset
      @amount = amount
      @start_date = start_date
      @end_date = end_date
      @frequency = frequency
      @current_price = current_price
    end

    def call
      comparison = SimulationCalculatorService.call(
        asset: @comparison_asset, amount: @amount, start_date: @start_date, end_date: @end_date, frequency: @frequency,
        current_price: @current_price
      )
      return @main_result unless comparison

      @main_result.merge(comparison: comparison, chart_data: chart_data_with(comparison[:chart_data]))
    end

    private

    def chart_data_with(compared)
      main = @main_result[:chart_data]
      return main if compared[:labels].empty?

      values = compared[:datasets].find { |dataset| dataset[:key] == :portfolio_value }[:data]
      aligned_values = compared[:labels].zip(values).to_h.values_at(*main[:labels])
      # The two gaps would cover each other.
      main_series = main[:datasets].map { |dataset| dataset.except(:fill) }
      { labels: main[:labels], datasets: [*main_series, comparison_series(aligned_values)] }
    end

    def comparison_series(data)
      build_dataset(label: @comparison_asset.common_name, data: data, border_color: Charts::OptionsBuilderService::SLATE)
        .merge(spanGaps: true)
    end
  end
end
