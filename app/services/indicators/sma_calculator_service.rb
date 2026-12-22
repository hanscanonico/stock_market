# frozen_string_literal: true

module Indicators
  class SmaCalculatorService
    include Callable
    include WindowSums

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
      averages = window_sums(closes, @period).map { |sum| sum / @period.to_f }

      (Array.new(@period - 1) + averages).last(@asset_values.size)
    end
  end
end
