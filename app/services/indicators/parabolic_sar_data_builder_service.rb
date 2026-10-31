# frozen_string_literal: true

module Indicators
  class ParabolicSarDataBuilderService
    include Callable
    include ChartDatasetHelper

    PSAR_COLOR = "rgb(255, 159, 64)"

    def initialize(asset_values:, warmup_values: [], params: {})
      @asset_values = asset_values
      @warmup_values = warmup_values
      @params = params
    end

    def call
      data = ParabolicSarCalculatorService.call(
        asset_values: @asset_values,
        warmup_values: @warmup_values,
        params: @params
      ).fetch(:value)
      dataset = build_dataset(label: "PSAR", data: data, border_color: PSAR_COLOR)
      [dataset.merge(
        borderWidth: 0,
        pointRadius: 2,
        pointHoverRadius: 4,
        showLine: false,
        tension: 0
      )]
    end
  end
end
