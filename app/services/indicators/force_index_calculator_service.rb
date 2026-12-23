# frozen_string_literal: true

module Indicators
  class ForceIndexCalculatorService
    include Callable
    include ExponentialSmoothing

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
      return Array.new(@asset_values.size) if all_values.size < 2

      raw_fi = compute_raw(all_values)
      fi_ema = ema(raw_fi, @period)

      offset = @warmup_values.length
      fi_ema[offset..]
    end

    def compute_raw(values)
      Array.new(values.size, 0.0).tap do |fi|
        values.each_with_index do |bar, i|
          next if i.zero?

          fi[i] = (bar.close.to_f - values[i - 1].close.to_f) * bar.volume.to_f
        end
      end
    end
  end
end
