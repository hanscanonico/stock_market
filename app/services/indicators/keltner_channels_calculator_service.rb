# frozen_string_literal: true

module Indicators
  class KeltnerChannelsCalculatorService
    include Callable
    include NamedSeries

    OUTPUTS = %i[middle upper lower].freeze

    def initialize(asset_values:, warmup_values: [], params: {})
      @asset_values = asset_values
      @warmup_values = warmup_values
      @ema_period  = params.fetch(:ema_period, 20).to_i
      @atr_period  = params.fetch(:atr_period, 10).to_i
      @multiplier  = params.fetch(:multiplier, 2.0).to_f
    end

    def call
      series_from_rows(band_rows, OUTPUTS)
    end

    private

    def band_rows
      all_values = @warmup_values + @asset_values
      offset     = @warmup_values.length

      ema_all = EmaCalculatorService.call(asset_values: all_values, period: @ema_period,
                                          warmup_values: []).fetch(:value)
      atr_res = AtrCalculatorService.call(asset_values: all_values, period: @atr_period, warmup_values: [])
      atr_all = atr_res[:value]

      Array.new(@asset_values.size) do |i|
        full_i = i + offset
        ema = ema_all[full_i]
        atr = atr_all[full_i]
        next nil if ema.nil? || atr.nil?

        { middle: ema, upper: ema + (@multiplier * atr), lower: ema - (@multiplier * atr) }
      end
    end
  end
end
