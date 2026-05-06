# frozen_string_literal: true

module Indicators
  class BollingerBandsDataBuilderService
    include Callable
    include ChartDatasetHelper

    BB_COLORS = {
      10 => "rgb(20, 184, 166)",
      20 => "rgb(245, 158, 11)",
      50 => "rgb(139, 92, 246)"
    }.freeze

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
    end

    def call
      @periods.flat_map do |period|
        bands = BollingerBandsCalculatorService.call(asset_values: @asset_values, period: period,
                                                     warmup_values: @warmup_values)
        build_band_datasets(period, bands)
      end
    end

    private

    def build_band_datasets(period, bands)
      color = BB_COLORS.fetch(period)

      upper_data  = bands.map { |b| b&.dig(:upper) }
      middle_data = bands.map { |b| b&.dig(:middle) }
      lower_data  = bands.map { |b| b&.dig(:lower) }

      [
        build_bb_dataset("BB Upper #{period}", upper_data, color, dashed: true),
        build_bb_dataset("BB Middle #{period}", middle_data, color, dashed: false),
        build_bb_dataset("BB Lower #{period}", lower_data, color, dashed: true)
      ]
    end

    def build_bb_dataset(label, data, color, dashed:)
      dataset = build_dataset(label: label, data: data, border_color: color)
      dataset.merge(
        borderWidth: 1.5,
        pointRadius: 0,
        borderDash: dashed ? [4, 4] : []
      )
    end
  end
end
