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
      closes = (@warmup_values + @asset_values).map(&:close)
      averages = window_sums(closes).map { |sum| sum / @period.to_f }

      (Array.new(@period - 1) + averages).first(closes.size).last(@asset_values.size)
    end

    # A running sum is exact on stored prices, but would drift on the floats of an Arena replay.
    def window_sums(closes)
      return closes.each_cons(@period).map(&:sum) unless closes.all?(BigDecimal)

      sum = closes.first(@period).sum
      [sum] + closes.drop(@period).zip(closes).map { |entering, leaving| sum += entering - leaving }
    end
  end
end
