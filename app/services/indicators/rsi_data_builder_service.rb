# frozen_string_literal: true

module Indicators
  class RsiDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-rsi-* tokens in 00-design-tokens.css
    RSI_COLORS = {
      9 => "rgb(239, 68, 68)",
      14 => "rgb(14, 165, 233)",
      21 => "rgb(168, 85, 247)",
      25 => "rgb(251, 146, 60)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.map do |period|
        rsi_data = RsiCalculatorService.call(asset_values: @asset_values, period: period, warmup_values: @warmup_values)
        build_rsi_dataset(period, rsi_data)
      end
    end

    private

    def build_rsi_dataset(period, data)
      color = RSI_COLORS.fetch(period, "rgb(128, 128, 128)")
      dataset = build_dataset(label: "RSI #{period}", data: data, border_color: color)
      dataset.merge(
        borderWidth: 1.5,
        pointRadius: 0,
        pane: "rsi"
      )
    end
  end
end
