# frozen_string_literal: true

module Indicators
  class AroonDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-aroon-* tokens in 00-design-tokens.css
    AROON_COLORS = {
      14 => "rgb(239, 68, 68)",
      25 => "rgb(14, 165, 233)",
      50 => "rgb(168, 85, 247)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.flat_map do |period|
        result = AroonCalculatorService.call(asset_values: @asset_values, period: period,
                                             warmup_values: @warmup_values)
        color = AROON_COLORS.fetch(period, "rgb(128, 128, 128)")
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
