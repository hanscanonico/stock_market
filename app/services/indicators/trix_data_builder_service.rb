# frozen_string_literal: true

module Indicators
  class TrixDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-trix-* tokens in 00-design-tokens.css
    TRIX_COLORS = {
      9 => "rgb(251, 130, 44)",
      14 => "rgb(108, 117, 230)",
      25 => "rgb(52, 211, 153)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.map do |period|
        data = TrixCalculatorService.call(asset_values: @asset_values, period: period, warmup_values: @warmup_values)
        color = TRIX_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "TRIX #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "trix")
      end
    end
  end
end
