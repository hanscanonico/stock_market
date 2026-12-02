# frozen_string_literal: true

module Indicators
  class AroonDataBuilderService
    include Callable
    include ChartDatasetHelper

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.flat_map do |period|
        result = AroonCalculatorService.call(asset_values: @asset_values, period: period,
                                             warmup_values: @warmup_values)
        color = IndicatorConfig::REGISTRY.fetch(:aroon).color_for(period)
        [
          build_aroon_dataset("Aroon Up #{period}", color, result[:up], dashed: false),
          build_aroon_dataset("Aroon Down #{period}", color, result[:down], dashed: true)
        ]
      end
    end

    private

    def build_aroon_dataset(label, color, data, dashed:)
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "aroon", borderDash: dashed ? [4, 4] : [])
    end
  end
end
