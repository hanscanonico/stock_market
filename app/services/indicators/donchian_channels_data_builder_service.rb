# frozen_string_literal: true

module Indicators
  class DonchianChannelsDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-donchian_channels-* tokens in 00-design-tokens.css
    DC_COLORS = {
      10 => "rgb(239, 68, 68)",
      20 => "rgb(14, 165, 233)",
      55 => "rgb(168, 85, 247)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.flat_map do |period|
        bands = DonchianChannelsCalculatorService.call(
          asset_values: @asset_values,
          period: period,
          warmup_values: @warmup_values
        )
        color = DC_COLORS.fetch(period, "rgb(128, 128, 128)")
        [
          build_dc_dataset("DC Upper #{period}",  color, bands.map { |b| b&.dig(:upper) },  dashed: true),
          build_dc_dataset("DC Middle #{period}", color, bands.map { |b| b&.dig(:middle) }, dashed: false),
          build_dc_dataset("DC Lower #{period}",  color, bands.map { |b| b&.dig(:lower) },  dashed: true)
        ]
      end
    end

    private

    def build_dc_dataset(label, color, data, dashed:)
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(borderWidth: 1.5, pointRadius: 0, borderDash: dashed ? [4, 4] : [])
    end
  end
end
