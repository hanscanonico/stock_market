# frozen_string_literal: true

module Indicators
  class CoppockCurveDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-coppock_curve token in app-tokens.css
    CC_COLOR = "rgb(20, 184, 166)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      data = CoppockCurveCalculatorService.call(
        asset_values: @asset_values,
        warmup_values: @warmup_values
      ).fetch(:value)
      dataset = build_dataset(label: "Coppock", data: data, border_color: CC_COLOR)
      [dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "coppock_curve")]
    end
  end
end
