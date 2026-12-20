# frozen_string_literal: true

module Indicators
  class KamaCalculatorService
    include Callable

    FAST_K = (2.0 / (2 + 1))
    SLOW_K = (2.0 / (30 + 1))

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @period        = period
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      warmup_closes = @warmup_values.map { |v| v.close.to_f }
      actual_closes = @asset_values.map { |v| v.close.to_f }
      all_closes    = warmup_closes + actual_closes
      offset        = warmup_closes.length

      return actual_closes.map { nil } if all_closes.size < @period

      kama_all = compute_kama(all_closes)
      Array.new(actual_closes.size) { |i| kama_all[i + offset] }
    end

    def compute_kama(closes)
      kama = Array.new(closes.size)
      kama[@period - 1] = closes[@period - 1]
      (@period...closes.size).each { |i| kama[i] = next_kama(closes, kama, i) }
      kama
    end

    def next_kama(closes, kama, idx)
      sc = smoothing_constant(closes, idx)
      kama[idx - 1] + (sc * (closes[idx] - kama[idx - 1]))
    end

    def smoothing_constant(closes, idx)
      direction  = (closes[idx] - closes[idx - @period]).abs
      volatility = (0...@period).sum { |j| (closes[idx - j] - closes[idx - j - 1]).abs }
      er = volatility.zero? ? 0.0 : direction / volatility
      ((er * (FAST_K - SLOW_K)) + SLOW_K)**2
    end
  end
end
