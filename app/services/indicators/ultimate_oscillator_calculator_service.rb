# frozen_string_literal: true

module Indicators
  class UltimateOscillatorCalculatorService
    include Callable

    SHORT  = 7
    MEDIUM = 14
    LONG   = 28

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
      offset     = @warmup_values.length
      return Array.new(@asset_values.size) if all_values.size < LONG + 1

      bp, tr = compute_bp_tr(all_values)
      uo_all = compute_uo(bp, tr)
      Array.new(@asset_values.size) { |i| uo_all[i + offset] }
    end

    def compute_bp_tr(values)
      buying_pressure = Array.new(values.size)
      true_range      = Array.new(values.size)
      (1...values.size).each do |i|
        close      = values[i].close.to_f
        prev_close = values[i - 1].close.to_f
        true_low   = [values[i].low.to_f, prev_close].min
        true_high  = [values[i].high.to_f, prev_close].max
        buying_pressure[i] = close - true_low
        true_range[i]      = true_high - true_low
      end
      [buying_pressure, true_range]
    end

    def compute_uo(buying_pressure, true_range)
      uo = Array.new(buying_pressure.size)
      (LONG...buying_pressure.size).each do |i|
        avg_s = window_avg(buying_pressure, true_range, i, SHORT)
        avg_m = window_avg(buying_pressure, true_range, i, MEDIUM)
        avg_l = window_avg(buying_pressure, true_range, i, LONG)
        next if avg_s.nil? || avg_m.nil? || avg_l.nil?

        uo[i] = 100.0 * ((4 * avg_s) + (2 * avg_m) + avg_l) / 7.0
      end
      uo
    end

    def window_avg(buying_pressure, true_range, end_idx, length)
      sum_tr = true_range[(end_idx - length + 1)..end_idx].sum
      return nil if sum_tr.zero?

      buying_pressure[(end_idx - length + 1)..end_idx].sum / sum_tr
    end
  end
end
