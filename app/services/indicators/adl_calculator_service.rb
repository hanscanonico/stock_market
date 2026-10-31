# frozen_string_literal: true

module Indicators
  class AdlCalculatorService
    include Callable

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
      return [] if all_values.empty?

      adl_series = compute_adl(all_values)
      offset = @warmup_values.length
      adl_series[offset..]
    end

    def compute_adl(values)
      cumulative = 0.0
      values.map do |bar|
        high  = bar.high.to_f
        low   = bar.low.to_f
        close = bar.close.to_f
        vol   = bar.volume.to_f
        range = high - low

        clv = range.zero? ? 0.0 : ((close - low) - (high - close)) / range
        cumulative += clv * vol
        cumulative
      end
    end
  end
end
