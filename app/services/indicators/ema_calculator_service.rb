# frozen_string_literal: true

module Indicators
  class EmaCalculatorService
    include Callable
    include ExponentialSmoothing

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

      return actual_closes.map { nil } if all_closes.size < @period

      ema_all = ema(all_closes, @period)
      actual_closes.each_with_index.map { |_, i| ema_all[i + offset] }
    end
  end
end
