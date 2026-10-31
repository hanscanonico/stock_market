# frozen_string_literal: true

module Indicators
  class AdlDataBuilderService
    include Callable
    include ChartDatasetHelper

    ADL_COLOR = "rgb(52, 211, 153)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      data    = AdlCalculatorService.call(asset_values: @asset_values, warmup_values: @warmup_values).fetch(:value)
      dataset = build_dataset(label: "ADL", data: data, border_color: ADL_COLOR)
      [dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "adl")]
    end
  end
end
