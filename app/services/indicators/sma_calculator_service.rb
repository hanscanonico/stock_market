# frozen_string_literal: true

module Indicators
  class SmaCalculatorService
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
      warmup_closes = @warmup_values.map(&:close)
      actual_closes = @asset_values.map(&:close)
      all_closes = warmup_closes + actual_closes
      offset = warmup_closes.length

      actual_closes.each_with_index.map do |_, i|
        full_i = i + offset
        next nil if full_i < @period - 1

        window = all_closes[(full_i - @period + 1)..full_i]
        window.sum / @period.to_f
      end
    end
  end
end
