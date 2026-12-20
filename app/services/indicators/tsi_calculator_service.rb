# frozen_string_literal: true

module Indicators
  class TsiCalculatorService
    include Callable

    LONG  = 25
    SHORT = 13

    TsiValue = Struct.new(:close)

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
      smoothed_mom     = double_ema(momentum)
      smoothed_abs_mom = double_ema(abs_mom)

      smoothed_mom.zip(smoothed_abs_mom).map do |num, den|
        num && den && !den.zero? ? 100.0 * num / den : nil
      end
    end

    def compute_momentum(closes)
      Array.new(closes.size).tap do |result|
        (1...closes.size).each { |i| result[i] = closes[i] - closes[i - 1] }
      end
    end

    def double_ema(series)
      first_idx = series.index { |v| !v.nil? }
      return Array.new(series.size) if first_idx.nil?

      structs = series[first_idx..].map { |v| TsiValue.new(v || 0.0) }
      first   = EmaCalculatorService.call(asset_values: structs, period: LONG).fetch(:value)
      first_structs = first.map { |v| TsiValue.new(v) }
      second = ema_with_nils(first_structs, SHORT)

      Array.new(first_idx) + second
    end

    def ema_with_nils(structs, period)
      values = structs.map(&:close)
      start  = values.index { |v| !v.nil? }
      return Array.new(values.size) if start.nil? || values.size - start < period

      tail   = values[start..].map { |v| TsiValue.new(v) }
      result = EmaCalculatorService.call(asset_values: tail, period: period).fetch(:value)
      Array.new(start) + result
    end
  end
end
