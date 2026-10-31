# frozen_string_literal: true

module Indicators
  class TsiDataBuilderService
    include Callable
    include ChartDatasetHelper

    TSI_COLOR = "rgb(59, 130, 246)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      data    = TsiCalculatorService.call(asset_values: @asset_values, warmup_values: @warmup_values).fetch(:value)
      dataset = build_dataset(label: "TSI (25,13)", data: data, border_color: TSI_COLOR)
      [dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "tsi")]
    end
  end
end
