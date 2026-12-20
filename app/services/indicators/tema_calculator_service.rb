# frozen_string_literal: true

module Indicators
  class TemaCalculatorService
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

      ema1 = compute_ema_series(all_closes)
      ema2 = compute_ema_series(ema1)
      ema3 = compute_ema_series(ema2)

      Array.new(actual_closes.size) { |idx| combine(ema1, ema2, ema3, idx + offset) }
    end

    def combine(ema1, ema2, ema3, idx)
      e1 = ema1[idx]
      e2 = ema2[idx]
      e3 = ema3[idx]
      return nil if e1.nil? || e2.nil? || e3.nil?

      (3 * e1) - (3 * e2) + e3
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
  end
end
