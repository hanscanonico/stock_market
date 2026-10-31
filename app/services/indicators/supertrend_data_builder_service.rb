# frozen_string_literal: true

module Indicators
  class SupertrendDataBuilderService
    include Callable
    include ChartDatasetHelper

    SUPERTREND_COLOR = "rgb(16, 185, 129)"

    def initialize(asset_values:, warmup_values: [], params: {})
      @asset_values = asset_values
      @warmup_values = warmup_values
      @params = params
    end

    def call
      data = SupertrendCalculatorService.call(
        asset_values: @asset_values,
        warmup_values: @warmup_values,
        params: @params
      ).fetch(:value)
      dataset = build_dataset(label: "ST", data: data, border_color: SUPERTREND_COLOR)
      [dataset.merge(borderWidth: 2, pointRadius: 0)]
    end
  end
end
