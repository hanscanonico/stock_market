# frozen_string_literal: true

module Indicators
  class PpoDataBuilderService
    include Callable
    include ChartDatasetHelper

    SIGNAL_COLOR = "rgb(249, 115, 22)"
    BAR_POSITIVE = "rgba(34, 197, 94, 0.6)"
    BAR_NEGATIVE = "rgba(239, 68, 68, 0.6)"

    # The periods: kwarg is accepted for registry parity but ignored — PPO uses fixed (12,26,9).
    def initialize(asset_values:, warmup_values: [], **)
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      result = PpoCalculatorService.call(asset_values: @asset_values, warmup_values: @warmup_values)

      [
        build_dataset(label: "PPO (12,26,9)", data: result[:ppo], border_color: IndicatorConfig::REGISTRY.fetch(:ppo).color_for(26))
          .merge(type: "line", borderWidth: 1.5, pointRadius: 0, pane: "ppo"),
        build_dataset(label: "Signal (9)", data: result[:signal], border_color: SIGNAL_COLOR)
          .merge(type: "line", borderWidth: 1.5, pointRadius: 0, pane: "ppo"),
        {
          label: "Histogram",
          type: "bar",
          data: result[:histogram],
          backgroundColor: histogram_colors(result[:histogram]),
          borderWidth: 0,
          pane: "ppo"
        }
      ]
    end

    private

    def histogram_colors(data)
      data.map { |v| v.nil? || v >= 0 ? BAR_POSITIVE : BAR_NEGATIVE }
    end
  end
end
