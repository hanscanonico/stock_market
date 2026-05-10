# frozen_string_literal: true

module Indicators
  class AtrDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-atr-* tokens in 00-design-tokens.css
    ATR_COLORS = {
      7 => "rgb(16, 185, 129)",
      14 => "rgb(234, 88, 12)",
      21 => "rgb(99, 102, 241)",
      28 => "rgb(244, 114, 182)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.map do |period|
        result = AtrCalculatorService.call(asset_values: @asset_values, period: period,
                                           warmup_values: @warmup_values)
        color = ATR_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "ATR #{period}", data: result[:value], border_color: color)
        dataset.merge(
          borderWidth: 1.5,
          pointRadius: 0,
          pane: "atr"
        )
      end
    end
  end
end
