# frozen_string_literal: true

module Indicators
  class ChaikinOscillatorCalculatorService
    include Callable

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
      fast_ema   = compute_ema(adl_series, FAST_PERIOD)
      slow_ema   = compute_ema(adl_series, SLOW_PERIOD)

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

    def compute_ema(series, period)
      result = Array.new(series.size)
      return result if series.size < period

      result[period - 1] = series[0, period].sum / period.to_f
      k = 2.0 / (period + 1)
      (period...series.size).each do |i|
        result[i] = (series[i] * k) + (result[i - 1] * (1 - k))
      end
      result
    end
  end
end
