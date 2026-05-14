# frozen_string_literal: true

module Indicators
  class KeltnerChannelsDataBuilderService
    include Callable
    include ChartDatasetHelper

    KC_COLOR = "rgb(251, 191, 36)"

    def initialize(asset_values:, warmup_values: [], params: {})
      @asset_values = asset_values
      @warmup_values = warmup_values
      @params = params
    end

    def call
      bands = KeltnerChannelsCalculatorService.call(
        asset_values: @asset_values,
        warmup_values: @warmup_values,
        params: @params
      )

      upper_data  = bands.map { |b| b&.dig(:upper) }
      middle_data = bands.map { |b| b&.dig(:middle) }
      lower_data  = bands.map { |b| b&.dig(:lower) }

      [
        build_kc_dataset("KC Upper", upper_data, dashed: true),
        build_kc_dataset("KC Middle", middle_data, dashed: false),
        build_kc_dataset("KC Lower", lower_data, dashed: true)
      ]
    end

    private

    def build_kc_dataset(label, data, dashed:)
      dataset = build_dataset(label: label, data: data, border_color: KC_COLOR)
      dataset.merge(borderWidth: 1.5, pointRadius: 0, borderDash: dashed ? [4, 4] : [])
    end
  end
end
