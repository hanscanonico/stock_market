# frozen_string_literal: true

module Indicators
  class ObvCalculatorService
    include Callable

    def initialize(asset_values:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      all_values = @warmup_values + @asset_values
      return [] if all_values.empty?

      obv_series = compute_obv(all_values)
      offset = @warmup_values.length
      obv_series[offset..]
    end

    def compute_obv(values)
      obv = Array.new(values.size)
      obv[0] = 0.0

      values.each_with_index do |bar, i|
        next if i.zero?

        prev_close = values[i - 1].close.to_f
        close      = bar.close.to_f
        volume     = bar.volume.to_f

        obv[i] = if close > prev_close
                   obv[i - 1] + volume
                 elsif close < prev_close
                   obv[i - 1] - volume
                 else
                   obv[i - 1]
                 end
      end

      obv
    end
  end
end
