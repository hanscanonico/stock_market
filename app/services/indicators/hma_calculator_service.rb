# frozen_string_literal: true

module Indicators
  class HmaCalculatorService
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

      half_period = [@period / 2, 1].max
      sqrt_period = [Math.sqrt(@period).round, 1].max

      wma_half = WmaCalculatorService.compute_wma_series(all_closes, half_period)
      wma_full = WmaCalculatorService.compute_wma_series(all_closes, @period)

      diff = build_diff_series(wma_half, wma_full)
      hma_all = compute_wma_on_series(diff, sqrt_period)
      Array.new(actual_closes.size) { |i| hma_all[i + offset] }
    end

    def build_diff_series(wma_half, wma_full)
      wma_half.each_index.map do |i|
        next nil if wma_half[i].nil? || wma_full[i].nil?

        (2 * wma_half[i]) - wma_full[i]
      end
    end

    def compute_wma_on_series(values, period)
      result = Array.new(values.size)
      values.each_with_index do |_, i|
        next if i < period - 1

        window = values[(i - period + 1)..i]
        next if window.compact.size < period

        result[i] = WmaCalculatorService.compute_wma(window)
      end
      result
    end
  end
end
