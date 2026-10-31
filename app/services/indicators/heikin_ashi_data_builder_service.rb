# frozen_string_literal: true

module Indicators
  class HeikinAshiDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-heikin_ashi token in app-tokens.css
    HA_COLOR = "rgb(59, 130, 246)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      ha_series = HeikinAshiCalculatorService.call(
        asset_values: @asset_values,
        warmup_values: @warmup_values
      )
      dataset = build_dataset(label: "HA Close", data: ha_series[:ha_close], border_color: HA_COLOR)
      [dataset.merge(borderWidth: 1.5, pointRadius: 0)]
    end
  end
end
