# frozen_string_literal: true

module Indicators
  class WmaDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-wma-* tokens in 00-design-tokens.css
    WMA_COLORS = {
      20 => "rgb(139, 92, 246)",
      50 => "rgb(6, 182, 212)",
      100 => "rgb(249, 115, 22)",
      200 => "rgb(16, 185, 129)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.map do |period|
        data = WmaCalculatorService.call(asset_values: @asset_values, period: period, warmup_values: @warmup_values)
        color = WMA_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "WMA #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0)
      end
    end
  end
end
