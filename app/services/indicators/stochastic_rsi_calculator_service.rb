# frozen_string_literal: true

module Indicators
  class StochasticRsiCalculatorService
    include Callable

    SMOOTH_K = 3
    SMOOTH_D = 3

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      all_values = @warmup_values + @asset_values
      offset     = @warmup_values.length

      return nil_result if all_values.size < (@period * 2) + SMOOTH_K + SMOOTH_D - 2

      rsi_all   = RsiCalculatorService.call(asset_values: all_values, period: @period, warmup_values: []).fetch(:value)
      k_raw     = compute_raw_k(rsi_all)
      k_slow    = sma(k_raw, SMOOTH_K)
      d_line    = sma(k_slow, SMOOTH_D)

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

    def compute_raw_k(rsi_values)
      Array.new(rsi_values.size).tap do |result|
        rsi_values.each_with_index do |rsi, i|
          next if i < @period - 1 || rsi.nil?

          window = rsi_values[(i - @period + 1)..i]
          next if window.compact.size < @period

          min_rsi = window.min
          max_rsi = window.max
          range   = max_rsi - min_rsi
          result[i] = range.zero? ? 50.0 : 100.0 * (rsi - min_rsi) / range
        end
      end
    end

    def sma(values, len)
      Array.new(values.size).tap do |result|
        values.each_with_index do |_, i|
          next if i < len - 1

          window = values[(i - len + 1)..i]
          next if window.compact.size < len

          result[i] = window.sum / len.to_f
        end
      end
    end
  end
end
