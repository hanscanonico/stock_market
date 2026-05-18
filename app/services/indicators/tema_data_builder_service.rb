# frozen_string_literal: true

module Indicators
  class TemaDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-tema-* tokens in 00-design-tokens.css
    TEMA_COLORS = {
      20 => "rgb(168, 85, 247)",
      50 => "rgb(52, 211, 153)",
      100 => "rgb(251, 130, 44)",
      200 => "rgb(244, 63, 94)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.map do |period|
        data = TemaCalculatorService.call(asset_values: @asset_values, period: period, warmup_values: @warmup_values)
        color = TEMA_COLORS.fetch(period, "rgb(128, 128, 128)")
        dataset = build_dataset(label: "TEMA #{period}", data: data, border_color: color)
        dataset.merge(borderWidth: 1.5, pointRadius: 0)
      end
    end
  end
end
