# frozen_string_literal: true

module Indicators
  class TrixCalculatorService
    include Callable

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

    def compute_ema_series(values)
      mult = 2.0 / (@period + 1)
      ema = Array.new(values.size)
      seed = ema_seed(values)
      return ema unless seed

      start, seed_val = seed
      ema[start] = seed_val
      ema_iterate(ema, values, start, mult)
      ema
    end

    def ema_seed(values)
      first = values.each_index.find { |i| !values[i].nil? }
      return unless first

      start = first + @period - 1
      return if start >= values.size

      window = values[first..start].compact
      return if window.size < @period

      [start, window.sum / @period.to_f]
    end

    def ema_iterate(ema, values, start, mult)
      ((start + 1)...values.size).each do |j|
        next if values[j].nil? || ema[j - 1].nil?

        ema[j] = (values[j] * mult) + (ema[j - 1] * (1 - mult))
      end
    end

    def compute_triple_ema(closes)
      ema1 = compute_ema_series(closes)
      ema2 = compute_ema_series(ema1)
      compute_ema_series(ema2)
    end
  end
end
