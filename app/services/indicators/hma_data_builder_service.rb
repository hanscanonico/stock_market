# frozen_string_literal: true

module Indicators
  class HmaDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-hma-* tokens in 00-design-tokens.css
    HMA_COLORS = {
      20 => "rgb(236, 72, 153)",
      50 => "rgb(20, 184, 166)",
      100 => "rgb(250, 204, 21)",
      200 => "rgb(99, 102, 241)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.map do |period|
        data = HmaCalculatorService.call(asset_values: @asset_values, period: period, warmup_values: @warmup_values)
        color = HMA_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "HMA #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0)
      end
    end
  end
end
