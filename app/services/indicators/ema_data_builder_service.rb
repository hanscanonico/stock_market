# frozen_string_literal: true

module Indicators
  class EmaDataBuilderService
    include Callable
    include ChartDatasetHelper

    EMA_COLORS = {
      20 => "rgb(34, 197, 94)",
      50 => "rgb(220, 38, 38)",
      100 => "rgb(217, 70, 239)",
      200 => "rgb(120, 53, 15)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.map do |period|
        ema_data = EmaCalculatorService.call(asset_values: @asset_values, period: period, warmup_values: @warmup_values)
        build_ema_dataset(period, ema_data)
      end
    end

    private

    def build_ema_dataset(period, data)
      color = EMA_COLORS.fetch(period, "rgb(128, 128, 128)")
      dataset = build_dataset(label: "EMA #{period}", data: data, border_color: color)
      dataset.merge(
        borderWidth: 1.5,
        pointRadius: 0
      )
    end
  end
end
