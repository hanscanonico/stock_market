# frozen_string_literal: true

module Indicators
  class DonchianChannelsCalculatorService
    include Callable

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      all_data = ohlc(@warmup_values) + ohlc(@asset_values)
      offset   = @warmup_values.length
      return nil_result if all_data.size < @period

      @asset_values.size.times.map do |i|
        full_i = i + offset
        next nil if full_i < @period - 1

        window = all_data[(full_i - @period + 1)..full_i]
        high   = window.map { |b| b[:high] }.max
        low    = window.map { |b| b[:low] }.min
        { upper: high, middle: (high + low) / 2.0, lower: low }
      end
    end

    private

    def nil_result
      Array.new(@asset_values.size)
    end

    def ohlc(values)
      values.map { |v| { high: v.high.to_f, low: v.low.to_f } }
    end
  end
end
