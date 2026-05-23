# frozen_string_literal: true

module Indicators
  class ChoppinessIndexDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-choppiness_index-* tokens in 00-design-tokens.css
    CHOP_COLORS = {
      14 => "rgb(167, 139, 250)",
      20 => "rgb(139, 92, 246)",
      50 => "rgb(109, 40, 217)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.map do |period|
        data = ChoppinessIndexCalculatorService.call(
          asset_values: @asset_values,
          period: period,
          warmup_values: @warmup_values
        )
        color = CHOP_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "CHOP #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "choppiness_index")
      end
    end
  end
end
