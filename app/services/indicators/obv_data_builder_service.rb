# frozen_string_literal: true

module Indicators
  class ObvDataBuilderService
    include Callable
    include ChartDatasetHelper

    OBV_COLOR = "rgb(16, 185, 129)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
    end

    def call
      data = ObvCalculatorService.call(asset_values: @asset_values, warmup_values: @warmup_values).fetch(:value)
      dataset = build_dataset(label: "OBV", data: data, border_color: OBV_COLOR)
      [dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "obv")]
    end
  end
end
