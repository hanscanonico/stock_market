# frozen_string_literal: true

module Indicators
  class MacdDataBuilderService
    include Callable
    include ChartDatasetHelper

    SIGNAL_COLOR  = "rgb(249, 115, 22)"
    BAR_POSITIVE  = "rgba(34, 197, 94, 0.6)"
    BAR_NEGATIVE  = "rgba(239, 68, 68, 0.6)"

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.flat_map { build_macd_datasets }
    end

    private

    def build_macd_datasets
      result = MacdCalculatorService.call(asset_values: @asset_values, warmup_values: @warmup_values)

      [
        build_dataset(label: "MACD (12,26,9)", data: result[:macd], border_color: IndicatorConfig::REGISTRY.fetch(:macd).color_for(26))
          .merge(type: "line", borderWidth: 1.5, pointRadius: 0, pane: "macd"),
        build_dataset(label: "Signal (9)", data: result[:signal], border_color: SIGNAL_COLOR)
          .merge(type: "line", borderWidth: 1.5, pointRadius: 0, pane: "macd"),
        {
          label: "Histogram",
          type: "bar",
          data: result[:histogram],
          backgroundColor: histogram_colors(result[:histogram]),
          borderWidth: 0,
          pane: "macd"
        }
      ]
    end

    def histogram_colors(data)
      data.map { |v| v.nil? || v >= 0 ? BAR_POSITIVE : BAR_NEGATIVE }
    end
  end
end
