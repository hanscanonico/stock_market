# frozen_string_literal: true

module Indicators
  class ChaikinVolatilityDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-chaikin_volatility token in app-tokens.css
    CV_COLOR = "rgb(249, 115, 22)"

    def initialize(asset_values:, warmup_values: [], params: {})
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @params        = params
    end

    def call
      data = ChaikinVolatilityCalculatorService.call(
        asset_values: @asset_values,
        warmup_values: @warmup_values,
        params: @params
      ).fetch(:value)
      dataset = build_dataset(label: "ChaikinVol", data: data, border_color: CV_COLOR)
      [dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "chaikin_volatility")]
    end
  end
end
