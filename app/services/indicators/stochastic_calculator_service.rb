# frozen_string_literal: true

module Indicators
  class StochasticCalculatorService
    include Callable

    SMOOTH_K = 3
    SMOOTH_D = 3

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      all_data = ohlc(@warmup_values) + ohlc(@asset_values)
      offset = @warmup_values.length
      # SMOOTH_K + SMOOTH_D - 2 = 4 extra bars beyond the base period; must match warmup_extra in IndicatorConfig
      return nil_result if all_data.size < @period + SMOOTH_K + SMOOTH_D - 2

      k_raw  = compute_raw_k(all_data)
      k_slow = sma(k_raw, SMOOTH_K)
      d_line = sma(k_slow, SMOOTH_D)

      size = @asset_values.size
      {
        k: (0...size).map { |i| k_slow[i + offset] },
        d: (0...size).map { |i| d_line[i + offset] }
      }
    end

    private

    def nil_result
      size = @asset_values.size
      { k: Array.new(size), d: Array.new(size) }
    end

    def ohlc(values)
      values.map { |v| { high: v.high, low: v.low, close: v.close } }
    end

    def compute_raw_k(data)
      Array.new(data.size).tap do |result|
        data.each_with_index do |bar, i|
          next if i < @period - 1

          window  = data[(i - @period + 1)..i]
          highest = window.map { |b| b[:high] }.max
          lowest  = window.map { |b| b[:low] }.min
          range   = highest - lowest
          result[i] = range.zero? ? 50.0 : 100.0 * (bar[:close] - lowest) / range
        end
      end
    end

    def sma(values, len)
      Array.new(values.size).tap do |result|
        values.each_with_index do |_, i|
          next if i < len - 1

          window = values[(i - len + 1)..i]
          next if window.any?(&:nil?)

          result[i] = window.sum / len.to_f
        end
      end
    end
  end
end
