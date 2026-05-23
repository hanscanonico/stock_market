# frozen_string_literal: true

module Indicators
  class ElderRayDataBuilderService
    include Callable
    include ChartDatasetHelper

    BULL_COLOR = "rgb(34, 197, 94)"
    BEAR_COLOR = "rgb(239, 68, 68)"

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.flat_map do |period|
        result = ElderRayCalculatorService.call(
          asset_values: @asset_values,
          period: period,
          warmup_values: @warmup_values
        )
        build_elder_ray_datasets(period, result)
      end
    end

    private

    def build_elder_ray_datasets(period, result)
      [
        build_line("Bull Power #{period}", result[:bull_power], BULL_COLOR),
        build_line("Bear Power #{period}", result[:bear_power], BEAR_COLOR, dashed: true)
      ]
    end

    def build_line(label, data, color, dashed: false)
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(
        borderWidth: 1.5,
        pointRadius: 0,
        borderDash: dashed ? [4, 4] : [],
        pane: "elder_ray"
      )
    end
  end
end
