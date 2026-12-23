# frozen_string_literal: true

module Indicators
  class KamaCalculatorService
    include Callable
    include WindowSums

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
      volatilities = window_sums(closes.each_cons(2).map { |before, after| (after - before).abs }, @period)
      kama = Array.new(closes.size)
      kama[@period - 1] = closes[@period - 1]
      volatilities.each.with_index(@period) do |volatility, i|
        kama[i] = kama[i - 1] + (smoothing_constant(closes, i, volatility) * (closes[i] - kama[i - 1]))
      end
      kama
    end

    def smoothing_constant(closes, idx, volatility)
      direction = (closes[idx] - closes[idx - @period]).abs
      er = volatility.zero? ? 0.0 : direction / volatility
      ((er * (FAST_K - SLOW_K)) + SLOW_K)**2
    end
  end
end
