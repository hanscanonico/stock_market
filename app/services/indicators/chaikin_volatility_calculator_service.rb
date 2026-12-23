# frozen_string_literal: true

module Indicators
  class ChaikinVolatilityCalculatorService
    include Callable
    include ExponentialSmoothing

    def initialize(asset_values:, warmup_values: [], params: {})
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @period        = params.fetch(:period, 10).to_i
      @smooth        = params.fetch(:smooth, 10).to_i
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      all_values = @warmup_values + @asset_values
      offset     = @warmup_values.length
      return Array.new(@asset_values.size) if all_values.size < @smooth + @period

      hl_ranges  = all_values.map { |v| v.high.to_f - v.low.to_f }
      ema_series = ema(hl_ranges, @smooth)
      cv_all     = compute_cv(ema_series)

      Array.new(@asset_values.size) { |i| cv_all[i + offset] }
    end

    def compute_cv(ema_series)
      ema_series.each_with_index.map do |curr, i|
        next nil if curr.nil? || i < @period

        prev = ema_series[i - @period]
        next nil if prev.nil? || prev.zero?

        (curr - prev) / prev * 100.0
      end
    end
  end
end
