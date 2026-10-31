# frozen_string_literal: true

module Indicators
  class VwapDataBuilderService
    include Callable
    include ChartDatasetHelper

    VWAP_COLOR = "rgb(34, 197, 94)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
    end

    def call
      data    = VwapCalculatorService.call(asset_values: @asset_values, warmup_values: @warmup_values).fetch(:value)
      dataset = build_dataset(label: "VWAP", data: data, border_color: VWAP_COLOR)
      [dataset.merge(borderWidth: 1.5, pointRadius: 0)]
    end
  end
end
