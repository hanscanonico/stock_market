# frozen_string_literal: true

module Indicators
  class RocCalculatorService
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
      return Array.new(@asset_values.size) if all_values.size <= @period

      closes  = all_values.map { |v| v.close.to_f }
      roc_all = compute_roc(closes)
      Array.new(@asset_values.size) { |i| roc_all[i + offset] }
    end

    def compute_roc(closes)
      roc = Array.new(closes.size)
      closes.each_with_index do |close, i|
        next if i < @period

        prev      = closes[i - @period]
        roc[i]    = prev.zero? ? nil : (close - prev) / prev * 100.0
      end
      roc
    end
  end
end
