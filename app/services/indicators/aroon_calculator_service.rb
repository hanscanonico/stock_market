# frozen_string_literal: true

module Indicators
  class AroonCalculatorService
    include Callable

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      all_data = ohlc(@warmup_values) + ohlc(@asset_values)
      offset = @warmup_values.length

      return nil_result if all_data.size < @period + 1

      up_series, down_series = compute_series(all_data)

      size = @asset_values.size
      {
        up: (0...size).map { |i| up_series[i + offset] },
        down: (0...size).map { |i| down_series[i + offset] }
      }
    end

    private

    def compute_series(all_data)
      up_series   = Array.new(all_data.size)
      down_series = Array.new(all_data.size)

      all_data.each_with_index do |_, i|
        next if i < @period

        window = all_data[(i - @period)..i]
        # Index 0 = oldest bar, @period = newest bar; Aroon = (position of extreme) / period * 100
        high_pos = window.each_with_index.max_by { |b, _| b[:high] }.last
        low_pos  = window.each_with_index.min_by { |b, _| b[:low] }.last
        up_series[i]   = 100.0 * high_pos / @period
        down_series[i] = 100.0 * low_pos / @period
      end

      [up_series, down_series]
    end

    def nil_result
      size = @asset_values.size
      { up: Array.new(size), down: Array.new(size) }
    end

    def ohlc(values)
      values.map { |v| { high: v.high.to_f, low: v.low.to_f } }
    end
  end
end
