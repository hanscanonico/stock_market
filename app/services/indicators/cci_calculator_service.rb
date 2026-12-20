# frozen_string_literal: true

module Indicators
  class CciCalculatorService
    include Callable

    CONSTANT = 0.015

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
      all_values = @warmup_values + @asset_values
      offset = @warmup_values.length

      return Array.new(@asset_values.size) if all_values.size < @period

      cci_all = compute_cci(all_values)
      Array.new(@asset_values.size) { |i| cci_all[i + offset] }
    end

    def compute_cci(values)
      tp  = values.map { |v| (v.high.to_f + v.low.to_f + v.close.to_f) / 3.0 }
      cci = Array.new(values.size)

      values.each_with_index do |_, idx|
        next if idx < @period - 1

        cci[idx] = cci_at(tp, idx)
      end

      cci
    end

    def cci_at(typical_prices, idx)
      window   = typical_prices[(idx - @period + 1)..idx]
      mean     = window.sum / @period
      mean_dev = window.sum { |price| (price - mean).abs } / @period
      return nil if mean_dev.zero?

      (typical_prices[idx] - mean) / (CONSTANT * mean_dev)
    end
  end
end
