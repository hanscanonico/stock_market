# frozen_string_literal: true

module Indicators
  class BollingerBandsCalculatorService
    include Callable

    MULTIPLIER = 2

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      warmup_closes = @warmup_values.map(&:close)
      actual_closes = @asset_values.map(&:close)
      all_closes = warmup_closes + actual_closes
      offset = warmup_closes.length

      actual_closes.each_with_index.map do |_, i|
        full_i = i + offset
        next nil if full_i < @period - 1

        window = all_closes[(full_i - @period + 1)..full_i]
        middle = window.sum / @period.to_f
        # Population variance (÷N), not sample (÷N-1) — standard for Bollinger Bands
        variance = window.sum { |v| (v - middle)**2 } / @period.to_f
        stddev = Math.sqrt(variance)

        { middle: middle, upper: middle + (MULTIPLIER * stddev), lower: middle - (MULTIPLIER * stddev) }
      end
    end
  end
end
