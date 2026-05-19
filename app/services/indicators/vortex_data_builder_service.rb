# frozen_string_literal: true

module Indicators
  class VortexDataBuilderService
    include Callable
    include ChartDatasetHelper

    VI_PLUS_COLOR  = "rgb(34, 197, 94)"
    VI_MINUS_COLOR = "rgb(239, 68, 68)"

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.flat_map do |period|
        result = VortexCalculatorService.call(
          asset_values: @asset_values, period: period, warmup_values: @warmup_values
        )
        build_vortex_datasets(period, result)
      end
    end

    private

    def build_vortex_datasets(period, result)
      [
        build_line("VI+ #{period}", result[:vi_plus],  VI_PLUS_COLOR,  dashed: false),
        build_line("VI− #{period}", result[:vi_minus], VI_MINUS_COLOR, dashed: true)
      ]
    end

    def build_line(label, data, color, dashed:)
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(
        borderWidth: 1.5,
        pointRadius: 0,
        borderDash: dashed ? [4, 4] : [],
        pane: "vortex"
      )
    end
  end
end
