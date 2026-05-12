# frozen_string_literal: true

module Indicators
  class IchimokuDataBuilderService
    include Callable
    include ChartDatasetHelper

    TENKAN_COLOR   = "rgb(231, 76, 60)"
    KIJUN_COLOR    = "rgb(52, 152, 219)"
    SENKOU_A_COLOR = "rgb(34, 197, 94)"
    SENKOU_B_COLOR = "rgb(239, 68, 68)"
    CHIKOU_COLOR   = "rgb(168, 85, 247)"
    CLOUD_BG       = "rgba(34, 197, 94, 0.1)"

    def initialize(asset_values:, warmup_values: [], params: {})
      @asset_values = asset_values
      @warmup_values = warmup_values
      @params = params
    end

    def call
      result = IchimokuCalculatorService.call(
        asset_values: @asset_values,
        warmup_values: @warmup_values,
        params: @params
      )

      [
        line("Ichimoku Tenkan",   result[:tenkan],   TENKAN_COLOR,   1.5),
        line("Ichimoku Kijun",    result[:kijun],    KIJUN_COLOR,    1.5),
        cloud_line("Ichimoku Senkou A", result[:senkou_a], SENKOU_A_COLOR),
        line("Ichimoku Senkou B", result[:senkou_b], SENKOU_B_COLOR, 1.0),
        dashed_line("Ichimoku Chikou", result[:chikou], CHIKOU_COLOR)
      ]
    end

    private

    def line(label, data, color, width)
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(borderWidth: width, pointRadius: 0, fill: false)
    end

    def cloud_line(label, data, color)
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(
        borderWidth: 1.0,
        pointRadius: 0,
        fill: "+1",
        backgroundColor: CLOUD_BG
      )
    end

    def dashed_line(label, data, color)
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(borderWidth: 1.5, pointRadius: 0, fill: false, borderDash: [4, 4])
    end
  end
end
