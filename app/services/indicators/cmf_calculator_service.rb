# frozen_string_literal: true

module Indicators
  class CmfCalculatorService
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

      cmf_all = compute_cmf(all_values)
      Array.new(@asset_values.size) { |i| cmf_all[i + offset] }
    end

    def compute_cmf(values)
      volumes = values.map { |bar| bar.volume.to_f }
      flows   = values.zip(volumes).map { |bar, volume| money_flow_multiplier(bar) * volume }

      Array.new(values.size) do |last|
        next if last < @period - 1

        window = (last - @period + 1)..last
        volume = volumes[window].sum
        volume.zero? ? 0.0 : flows[window].sum / volume
      end
    end

    def money_flow_multiplier(bar)
      high  = bar.high.to_f
      low   = bar.low.to_f
      close = bar.close.to_f
      range = high - low
      return 0.0 if range.zero?

      ((close - low) - (high - close)) / range
    end
  end
end
