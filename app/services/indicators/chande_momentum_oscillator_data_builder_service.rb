# frozen_string_literal: true

module Indicators
  class ChandeMomentumOscillatorDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-chande_momentum_oscillator-* tokens in 00-design-tokens.css
    CMO_COLORS = {
      9 => "rgb(250, 204, 21)",
      14 => "rgb(234, 179, 8)",
      20 => "rgb(161, 98, 7)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.map do |period|
        data = ChandeMomentumOscillatorCalculatorService.call(
          asset_values: @asset_values,
          period: period,
          warmup_values: @warmup_values
        )
        color = CMO_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "CMO #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "chande_momentum_oscillator")
      end
    end
  end
end
