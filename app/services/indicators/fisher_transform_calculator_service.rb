# frozen_string_literal: true

module Indicators
  class FisherTransformCalculatorService
    include Callable

    CLAMP = 0.999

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

      hl2_series = all_values.map { |v| (v.high.to_f + v.low.to_f) / 2.0 }
      fisher_all = compute_fisher(hl2_series)
      Array.new(@asset_values.size) { |i| fisher_all[i + offset] }
    end

    def compute_fisher(hl2)
      fisher = Array.new(hl2.size)
      prev_x      = 0.0
      prev_fisher = 0.0

      hl2.each_with_index do |_, i|
        next if i < @period - 1

        raw = normalized_price(hl2, i)
        x   = ((0.33 * raw) + (0.67 * prev_x)).clamp(-CLAMP, CLAMP)
        val = (0.5 * Math.log((1.0 + x) / (1.0 - x))) + (0.5 * prev_fisher)
        fisher[i]   = val
        prev_x      = x
        prev_fisher = val
      end
      fisher
    end

    def normalized_price(hl2, idx)
      window = hl2[(idx - @period + 1)..idx]
      min    = window.min
      range  = window.max - min
      return 0.0 if range.zero?

      (2.0 * ((hl2[idx] - min) / range)) - 1.0
    end
  end
end
