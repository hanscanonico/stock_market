# frozen_string_literal: true

module Indicators
  class ChoppinessIndexCalculatorService
    include Callable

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
      all_values = @warmup_values + @asset_values
      offset     = @warmup_values.length

      return @asset_values.map { nil } if all_values.size < @period

      chop_all = compute_choppiness(all_values)
      Array.new(@asset_values.size) { |i| chop_all[i + offset] }
    end

    def compute_choppiness(values)
      chop = Array.new(values.size)

      values.each_with_index do |_, i|
        next if i < @period - 1

        window     = values[(i - @period + 1)..i]
        atr_sum    = sum_atr1(values, i)
        high_max   = window.map { |v| v.high.to_f }.max
        low_min    = window.map { |v| v.low.to_f }.min
        range      = high_max - low_min

        next if range.zero? || atr_sum.zero?

        chop[i] = 100.0 * Math.log10(atr_sum / range) / Math.log10(@period)
      end

      chop
    end

    def sum_atr1(values, end_idx)
      start_idx = end_idx - @period + 1
      total = 0.0
      (start_idx..end_idx).each do |i|
        bar  = values[i]
        high = bar.high.to_f
        low  = bar.low.to_f
        tr   = if i.zero?
                 high - low
               else
                 prev_close = values[i - 1].close.to_f
                 [(high - low), (high - prev_close).abs, (low - prev_close).abs].max
               end
        total += tr
      end
      total
    end
  end
end
