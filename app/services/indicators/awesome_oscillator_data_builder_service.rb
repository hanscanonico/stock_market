# frozen_string_literal: true

module Indicators
  class AwesomeOscillatorDataBuilderService
    include Callable
    include ChartDatasetHelper

    BAR_POSITIVE = "rgba(34, 197, 94, 0.7)"
    BAR_NEGATIVE = "rgba(239, 68, 68, 0.7)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      data = AwesomeOscillatorCalculatorService.call(
        asset_values: @asset_values,
        warmup_values: @warmup_values
      ).fetch(:value)
      [
        {
          label: "AO",
          type: "bar",
          data: data,
          backgroundColor: bar_colors(data),
          borderWidth: 0,
          pane: "awesome_oscillator"
        }
      ]
    end

    private

    def bar_colors(data)
      prev = nil
      data.map do |val|
        color = val.nil? || prev.nil? || val >= prev ? BAR_POSITIVE : BAR_NEGATIVE
        prev = val unless val.nil?
        color
      end
    end
  end
end
