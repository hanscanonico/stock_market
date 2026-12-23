# frozen_string_literal: true

module Indicators
  class ElderRayCalculatorService
    include Callable
    include ExponentialSmoothing

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @period        = period
    end

    def call
      all_values = @warmup_values + @asset_values
      return empty_result if all_values.size < @period

      ema_all = ema(all_values.map { |v| v.close.to_f }, @period)
      compute_powers(all_values, ema_all)
    end

    private

    def empty_result
      size = @asset_values.size
      { bull_power: Array.new(size), bear_power: Array.new(size) }
    end

    def compute_powers(all_values, ema_all)
      offset   = @warmup_values.length
      size     = @asset_values.size
      bull_all = all_values.zip(ema_all).map { |v, e| e.nil? ? nil : v.high.to_f - e }
      bear_all = all_values.zip(ema_all).map { |v, e| e.nil? ? nil : v.low.to_f - e }
      {
        bull_power: Array.new(size) { |i| bull_all[i + offset] },
        bear_power: Array.new(size) { |i| bear_all[i + offset] }
      }
    end
  end
end
