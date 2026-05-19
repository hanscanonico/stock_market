# frozen_string_literal: true

module Indicators
  class FisherTransformDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-fisher_transform-* tokens in 00-design-tokens.css
    FISHER_COLORS = {
      9 => "rgb(239, 68, 68)",
      10 => "rgb(14, 165, 233)",
      14 => "rgb(168, 85, 247)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.map do |period|
        data = FisherTransformCalculatorService.call(
          asset_values: @asset_values, period: period, warmup_values: @warmup_values
        )
        color   = FISHER_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "Fisher #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "fisher_transform")
      end
    end
  end
end
