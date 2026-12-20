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
      cmf = Array.new(values.size)
      values.each_with_index do |_, bar_idx|
        next if bar_idx < @period - 1

        cmf[bar_idx] = cmf_at(values[(bar_idx - @period + 1)..bar_idx])
      end
      cmf
    end

    def cmf_at(window)
      sum_vol = 0.0
      sum_mfv = 0.0
      window.each do |bar|
        vol     = bar.volume.to_f
        mfm     = money_flow_multiplier(bar)
        sum_mfv += mfm * vol
        sum_vol += vol
      end
      sum_vol.zero? ? 0.0 : sum_mfv / sum_vol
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
