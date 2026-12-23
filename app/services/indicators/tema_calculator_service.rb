# frozen_string_literal: true

module Indicators
  class TemaCalculatorService
    include Callable
    include ExponentialSmoothing

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      warmup_closes = @warmup_values.map { |v| v.close.to_f }
      actual_closes = @asset_values.map { |v| v.close.to_f }
      all_closes = warmup_closes + actual_closes
      offset = warmup_closes.length

      return actual_closes.map { nil } if all_closes.size < @period

      ema1 = ema(all_closes, @period)
      ema2 = ema(ema1, @period)
      ema3 = ema(ema2, @period)

      Array.new(actual_closes.size) { |idx| combine(ema1, ema2, ema3, idx + offset) }
    end

    def combine(ema1, ema2, ema3, idx)
      e1 = ema1[idx]
      e2 = ema2[idx]
      e3 = ema3[idx]
      return nil if e1.nil? || e2.nil? || e3.nil?

      (3 * e1) - (3 * e2) + e3
    end
  end
end
