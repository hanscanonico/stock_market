# frozen_string_literal: true

module Indicators
  class ForceIndexDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-force_index-* tokens in 00-design-tokens.css
    COLORS = {
      9 => "rgb(239, 68, 68)",
      13 => "rgb(14, 165, 233)",
      21 => "rgb(168, 85, 247)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.map do |period|
        data = ForceIndexCalculatorService.call(
          asset_values: @asset_values, period: period, warmup_values: @warmup_values
        )
        color   = COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "FI #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "force_index")
      end
    end
  end
end
