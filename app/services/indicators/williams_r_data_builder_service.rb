# frozen_string_literal: true

module Indicators
  class WilliamsRDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-williams_r-* tokens in 00-design-tokens.css
    WILLIAMS_R_COLORS = {
      9 => "rgb(239, 68, 68)",
      14 => "rgb(14, 165, 233)",
      21 => "rgb(168, 85, 247)",
      28 => "rgb(251, 146, 60)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.map do |period|
        data  = WilliamsRCalculatorService.call(asset_values: @asset_values, period: period,
                                                warmup_values: @warmup_values)
        color = WILLIAMS_R_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "Williams %R #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "williams_r")
      end
    end
  end
end
