# frozen_string_literal: true

module Indicators
  class ElderRayCalculatorService
    include Callable

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @period        = period
    end

    def call
      all_values = @warmup_values + @asset_values
      return empty_result if all_values.size < @period

      ema_all = compute_ema(all_values.map { |v| v.close.to_f })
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

    def compute_ema(closes)
      result = Array.new(closes.size)
      return result if closes.size < @period

      result[@period - 1] = closes[0, @period].sum / @period.to_f
      k = 2.0 / (@period + 1)
      (@period...closes.size).each do |i|
        result[i] = (closes[i] * k) + (result[i - 1] * (1 - k))
      end
      result
    end
  end
end
