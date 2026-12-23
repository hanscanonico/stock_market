# frozen_string_literal: true

module Indicators
  class ChaikinOscillatorCalculatorService
    include Callable
    include ExponentialSmoothing

    FAST_PERIOD = 3
    SLOW_PERIOD = 10

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      all_values = @warmup_values + @asset_values
      offset     = @warmup_values.length

      return Array.new(@asset_values.size) if all_values.size < SLOW_PERIOD

      adl_series = compute_adl(all_values)
      fast_ema   = ema(adl_series, FAST_PERIOD)
      slow_ema   = ema(adl_series, SLOW_PERIOD)

      osc_all = fast_ema.zip(slow_ema).map do |f, s|
        next nil if f.nil? || s.nil?

        f - s
      end

      Array.new(@asset_values.size) { |i| osc_all[i + offset] }
    end

    def compute_adl(values)
      cumulative = 0.0
      values.map do |bar|
        high  = bar.high.to_f
        low   = bar.low.to_f
        close = bar.close.to_f
        vol   = bar.volume.to_f
        range = high - low
        clv   = range.zero? ? 0.0 : ((close - low) - (high - close)) / range
        cumulative += clv * vol
        cumulative
      end
    end
  end
end
