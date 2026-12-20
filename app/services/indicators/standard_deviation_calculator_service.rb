# frozen_string_literal: true

module Indicators
  class StandardDeviationCalculatorService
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
      all_values = @warmup_values + @asset_values
      offset     = @warmup_values.length
      return Array.new(@asset_values.size) if all_values.size < @period

      closes  = all_values.map { |v| v.close.to_f }
      std_all = compute_std(closes)
      Array.new(@asset_values.size) { |i| std_all[i + offset] }
    end

    def compute_std(closes)
      closes.each_with_index.map do |_, i|
        next nil if i < @period - 1

        window   = closes[(i - @period + 1)..i]
        mean     = window.sum / @period.to_f
        variance = window.sum { |v| (v - mean)**2 } / @period.to_f
        Math.sqrt(variance)
      end
    end
  end
end
