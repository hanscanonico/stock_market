# frozen_string_literal: true

module Indicators
  class TsiCalculatorService
    include Callable
    include ExponentialSmoothing

    LONG  = 25
    SHORT = 13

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
      return Array.new(@asset_values.size) if all_values.size < LONG + SHORT + 1

      tsi_all = compute_tsi_series(all_values)
      offset  = @warmup_values.length
      Array.new(@asset_values.size) { |i| tsi_all[i + offset] }
    end

    def compute_tsi_series(all_values)
      closes           = all_values.map { |v| v.close.to_f }
      momentum         = compute_momentum(closes)
      abs_mom          = momentum.map { |m| m&.abs }
      smoothed_mom     = ema(ema(momentum, LONG), SHORT)
      smoothed_abs_mom = ema(ema(abs_mom, LONG), SHORT)

      smoothed_mom.zip(smoothed_abs_mom).map do |num, den|
        num && den && !den.zero? ? 100.0 * num / den : nil
      end
    end

    def compute_momentum(closes)
      Array.new(closes.size).tap do |result|
        (1...closes.size).each { |i| result[i] = closes[i] - closes[i - 1] }
      end
    end
  end
end
