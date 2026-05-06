# frozen_string_literal: true

module Indicators
  class SmaDataBuilderService
    include Callable
    include ChartDatasetHelper

    SMA_COLORS = {
      20 => "rgb(255, 165, 0)",
      50 => "rgb(153, 102, 255)",
      100 => "rgb(255, 99, 132)",
      200 => "rgb(54, 162, 235)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.map do |period|
        sma_data = SmaCalculatorService.call(asset_values: @asset_values, period: period, warmup_values: @warmup_values)
        build_sma_dataset(period, sma_data)
      end
    end

    private

    def build_sma_dataset(period, data)
      color = SMA_COLORS.fetch(period, "rgb(128, 128, 128)")
      dataset = build_dataset(label: "SMA #{period}", data: data, border_color: color)
      dataset.merge(
        borderWidth: 1.5,
        pointRadius: 0
      )
    end
  end
end
