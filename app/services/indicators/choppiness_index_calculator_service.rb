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
      bars   = @warmup_values + @asset_values
      highs  = bars.map { |bar| bar.high.to_f }
      lows   = bars.map { |bar| bar.low.to_f }
      ranges = true_ranges(highs, lows, bars.map { |bar| bar.close.to_f })

      chop = Array.new(bars.size) do |i|
        next if i < @period - 1

        window = (i - @period + 1)..i
        choppiness(ranges[window].sum, highs[window].max - lows[window].min)
      end
      chop.last(@asset_values.size)
    end

    def true_ranges(highs, lows, closes)
      highs.each_index.map do |i|
        next highs[i] - lows[i] if i.zero?

        [highs[i] - lows[i], (highs[i] - closes[i - 1]).abs, (lows[i] - closes[i - 1]).abs].max
      end
    end

    def choppiness(ranges_sum, span)
      return if span.zero? || ranges_sum.zero?

      100.0 * Math.log10(ranges_sum / span) / Math.log10(@period)
    end
  end
end
