# frozen_string_literal: true

module Indicators
  class KamaDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-kama-* tokens in 00-design-tokens.css
    KAMA_COLORS = {
      10 => "rgb(253, 186, 116)",
      20 => "rgb(251, 146, 60)",
      30 => "rgb(234, 88, 12)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.map do |period|
        data  = KamaCalculatorService.call(asset_values: @asset_values, period: period, warmup_values: @warmup_values)
        color = KAMA_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "KAMA #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0)
      end
    end
  end
end
