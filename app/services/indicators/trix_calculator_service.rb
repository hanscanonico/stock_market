# frozen_string_literal: true

module Indicators
  class TrixCalculatorService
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

      triple_ema = compute_triple_ema(all_closes)
      trix_all = compute_roc(triple_ema)
      Array.new(actual_closes.size) { |i| trix_all[i + offset] }
    end

    def compute_roc(ema)
      result = Array.new(ema.size)
      ema.each_with_index do |val, i|
        next if i < 1

        prev = ema[i - 1]
        next if val.nil? || prev.nil? || prev.zero?

        result[i] = (val - prev) / prev * 100.0
      end
      result
    end

    def compute_triple_ema(closes)
      ema1 = ema(closes, @period)
      ema2 = ema(ema1, @period)
      ema(ema2, @period)
    end
  end
end
