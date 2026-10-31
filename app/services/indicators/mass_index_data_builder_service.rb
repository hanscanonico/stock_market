# frozen_string_literal: true

module Indicators
  class MassIndexDataBuilderService
    include Callable
    include ChartDatasetHelper

    MASS_INDEX_COLOR = "rgb(249, 115, 22)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      data    = MassIndexCalculatorService.call(asset_values: @asset_values,
                                                warmup_values: @warmup_values).fetch(:value)
      dataset = build_dataset(label: "Mass Index (25)", data: data, border_color: MASS_INDEX_COLOR)
      [dataset.merge(borderWidth: 1.5, pointRadius: 0, pane: "mass_index")]
    end
  end
end
