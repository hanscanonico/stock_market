# frozen_string_literal: true

module Indicators
  class WmaCalculatorService
    include Callable

    def self.compute_wma_series(closes, period)
      closes.each_with_index.map do |_, i|
        next nil if i < period - 1

        window = closes[(i - period + 1)..i]
        compute_wma(window)
      end
    end

    def self.compute_wma(window)
      n = window.size
      numerator = (1..n).sum { |weight| window[weight - 1] * weight }
      denominator = (n * (n + 1)) / 2.0
      numerator / denominator
    end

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

      wma_all = WmaCalculatorService.compute_wma_series(all_closes, @period)
      actual_closes.each_with_index.map { |_, i| wma_all[i + offset] }
    end
  end
end
