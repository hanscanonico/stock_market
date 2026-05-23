# frozen_string_literal: true

module Indicators
  class StandardDeviationDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-standard_deviation-* tokens in 00-design-tokens.css
    STD_DEV_COLORS = {
      10 => "rgb(239, 68, 68)",
      20 => "rgb(14, 165, 233)",
      50 => "rgb(168, 85, 247)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.map do |period|
        data = StandardDeviationCalculatorService.call(
          asset_values: @asset_values,
          period: period,
          warmup_values: @warmup_values
        )
        color   = STD_DEV_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "StdDev #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "standard_deviation")
      end
    end
  end
end
