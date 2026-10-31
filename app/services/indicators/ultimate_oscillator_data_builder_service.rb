# frozen_string_literal: true

module Indicators
  class UltimateOscillatorDataBuilderService
    include Callable
    include ChartDatasetHelper

    UO_COLOR = "rgb(168, 85, 247)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      data    = UltimateOscillatorCalculatorService.call(asset_values: @asset_values,
                                                         warmup_values: @warmup_values).fetch(:value)
      dataset = build_dataset(label: "UO (7,14,28)", data: data, border_color: UO_COLOR)
      [dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "ultimate_oscillator")]
    end
  end
end
