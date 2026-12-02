# frozen_string_literal: true

module Indicators
  class StochasticRsiDataBuilderService
    include Callable
    include ChartDatasetHelper

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.flat_map do |period|
        result = StochasticRsiCalculatorService.call(asset_values: @asset_values, period: period,
                                                     warmup_values: @warmup_values)
        color = IndicatorConfig::REGISTRY.fetch(:stochastic_rsi).color_for(period)
        [
          build_dataset_line("StochRSI %K #{period}", color, result[:k], dashed: false),
          build_dataset_line("StochRSI %D #{period}", color, result[:d], dashed: true)
        ]
      end
    end

    private

    def build_dataset_line(label, color, data, dashed:)
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "stochastic_rsi", borderDash: dashed ? [4, 4] : [])
    end
  end
end
