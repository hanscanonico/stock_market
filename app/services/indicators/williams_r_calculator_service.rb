# frozen_string_literal: true

module Indicators
  class WilliamsRCalculatorService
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
      all_data = ohlc(@warmup_values) + ohlc(@asset_values)
      offset = @warmup_values.length

      return Array.new(@asset_values.size) if all_data.size < @period

      Array.new(@asset_values.size) { |i| williams_r_at(all_data, i + offset) }
    end

    def williams_r_at(all_data, full_i)
      return nil if full_i < @period - 1

      window  = all_data[(full_i - @period + 1)..full_i]
      highest = window.pluck(:high).max
      lowest  = window.pluck(:low).min
      range   = highest - lowest
      range.zero? ? -50.0 : -100.0 * (highest - all_data[full_i][:close]) / range
    end

    def ohlc(values)
      values.map { |v| { high: v.high.to_f, low: v.low.to_f, close: v.close.to_f } }
    end
  end
end
