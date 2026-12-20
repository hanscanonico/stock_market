# frozen_string_literal: true

module Indicators
  class CoppockCurveCalculatorService
    include Callable

    ROC1_PERIOD = 14
    ROC2_PERIOD = 11
    WMA_PERIOD  = 10

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      all_values = @warmup_values + @asset_values
      offset     = @warmup_values.length
      closes     = all_values.map { |v| v.close.to_f }

      combined  = build_combined_roc(closes)
      wma_all   = WmaCalculatorService.compute_wma_series(combined.map { |v| v || 0.0 }, WMA_PERIOD)
      min_valid = ROC1_PERIOD + WMA_PERIOD - 1

      Array.new(@asset_values.size) do |i|
        idx = i + offset
        idx >= min_valid ? wma_all[idx] : nil
      end
    end

    def build_combined_roc(closes)
      long_roc  = compute_roc(closes, ROC1_PERIOD)
      short_roc = compute_roc(closes, ROC2_PERIOD)
      long_roc.zip(short_roc).map { |a, b| a && b ? a + b : nil }
    end

    def compute_roc(closes, period)
      closes.each_with_index.map do |close, i|
        next nil if i < period

        prev = closes[i - period]
        prev.zero? ? nil : (close - prev) / prev * 100.0
      end
    end
  end
end
