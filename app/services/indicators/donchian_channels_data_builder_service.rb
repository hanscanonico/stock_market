# frozen_string_literal: true

module Indicators
  class DonchianChannelsDataBuilderService
    include Callable
    include ChartDatasetHelper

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
        color = IndicatorConfig::REGISTRY.fetch(:donchian_channels).color_for(period)
        [
          build_dc_dataset("DC Upper #{period}",  color, bands[:upper],  dashed: true),
          build_dc_dataset("DC Middle #{period}", color, bands[:middle], dashed: false),
          build_dc_dataset("DC Lower #{period}",  color, bands[:lower],  dashed: true)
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
