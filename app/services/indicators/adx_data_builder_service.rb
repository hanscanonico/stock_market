# frozen_string_literal: true

module Indicators
  class AdxDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-adx-* tokens in 00-design-tokens.css
    ADX_COLORS = {
      14 => "rgb(59, 130, 246)",
      21 => "rgb(99, 102, 241)",
      28 => "rgb(139, 92, 246)"
    }.freeze

    DI_PLUS_COLOR  = "rgb(34, 197, 94)"
    DI_MINUS_COLOR = "rgb(239, 68, 68)"

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.flat_map do |period|
        result = AdxCalculatorService.call(
          asset_values: @asset_values,
          period: period,
          warmup_values: @warmup_values
        )
        build_adx_datasets(period, result)
      end
    end

    private

    def build_adx_datasets(period, result)
      adx_color = ADX_COLORS.fetch(period, "rgb(128, 128, 128)")

      [
        build_line("ADX #{period}",  result[:adx],      adx_color,      dashed: false),
        build_line("+DI #{period}",  result[:plus_di],  DI_PLUS_COLOR,  dashed: true),
        build_line("-DI #{period}",  result[:minus_di], DI_MINUS_COLOR, dashed: true)
      ]
    end

    def build_line(label, data, color, dashed:)
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(
        borderWidth: 1.5,
        pointRadius: 0,
        borderDash: dashed ? [4, 4] : [],
        pane: "adx"
      )
    end
  end
end
