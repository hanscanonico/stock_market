# frozen_string_literal: true

module Indicators
  class ChandeMomentumOscillatorCalculatorService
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
      warmup_closes = @warmup_values.map { |v| v.close.to_f }
      actual_closes = @asset_values.map { |v| v.close.to_f }
      all_closes    = warmup_closes + actual_closes
      offset        = warmup_closes.length

      # CMO needs period+1 values: the first output is at index @period, so size must exceed @period
      return actual_closes.map { nil } if all_closes.size <= @period

      cmo_all = compute_cmo(all_closes)
      Array.new(actual_closes.size) { |i| cmo_all[i + offset] }
    end

    def compute_cmo(closes)
      cmo = Array.new(closes.size)

      closes.each_with_index do |_, i|
        next if i < @period

        up_sum   = 0.0
        down_sum = 0.0

        (1..@period).each do |j|
          diff = closes[i - j + 1] - closes[i - j]
          if diff.positive?
            up_sum += diff
          else
            down_sum += diff.abs
          end
        end

        total = up_sum + down_sum
        cmo[i] = total.zero? ? 0.0 : 100.0 * (up_sum - down_sum) / total
      end

      cmo
    end
  end
end
