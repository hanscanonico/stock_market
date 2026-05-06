# frozen_string_literal: true

module Indicators
  class StochasticDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-stochastic-* tokens in 00-design-tokens.css
    STOCHASTIC_COLORS = {
      5 => "rgb(239, 68, 68)",
      9 => "rgb(14, 165, 233)",
      14 => "rgb(168, 85, 247)",
      21 => "rgb(251, 146, 60)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.flat_map do |period|
        result = StochasticCalculatorService.call(asset_values: @asset_values, period: period,
                                                  warmup_values: @warmup_values)
        [
          build_stochastic_dataset("Stoch %K #{period}", period, result[:k], dashed: false),
          build_stochastic_dataset("Stoch %D #{period}", period, result[:d], dashed: true)
        ]
      end
    end

    private

    def build_stochastic_dataset(label, period, data, dashed:)
      color = STOCHASTIC_COLORS.fetch(period, "rgb(128, 128, 128)")
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(
        borderWidth: 1.5,
        pointRadius: 0,
        pane: "stochastic",
        borderDash: dashed ? [4, 4] : []
      )
    end
  end
end
