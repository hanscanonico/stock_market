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
      highs = all_data.pluck(:high)
      lows  = all_data.pluck(:low)
      up_series   = Array.new(all_data.size)
      down_series = Array.new(all_data.size)

      (@period...all_data.size).each do |i|
        window_highs = highs[(i - @period)..i]
        window_lows  = lows[(i - @period)..i]
        # Position 0 is the oldest bar; a tie goes to the most recent bar, as in TA-Lib.
        up_series[i]   = 100.0 * window_highs.rindex(window_highs.max) / @period
        down_series[i] = 100.0 * window_lows.rindex(window_lows.min) / @period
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
