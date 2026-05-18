# frozen_string_literal: true

module Indicators
  class DemaDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-dema-* tokens in 00-design-tokens.css
    DEMA_COLORS = {
      20 => "rgb(239, 68, 68)",
      50 => "rgb(234, 88, 12)",
      100 => "rgb(34, 197, 94)",
      200 => "rgb(14, 165, 233)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.map do |period|
        data = DemaCalculatorService.call(asset_values: @asset_values, period: period, warmup_values: @warmup_values)
        color = DEMA_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "DEMA #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0)
      end
    end
  end
end
