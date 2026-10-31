# frozen_string_literal: true

module Indicators
  class ChaikinOscillatorDataBuilderService
    include Callable
    include ChartDatasetHelper

    CHAIKIN_OSC_COLOR = "rgb(20, 184, 166)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      data    = ChaikinOscillatorCalculatorService.call(asset_values: @asset_values,
                                                        warmup_values: @warmup_values).fetch(:value)
      dataset = build_dataset(label: "Chaikin Osc", data: data, border_color: CHAIKIN_OSC_COLOR)
      [dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "chaikin_oscillator")]
    end
  end
end
