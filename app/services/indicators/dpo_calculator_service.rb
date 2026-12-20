# frozen_string_literal: true

module Indicators
  class DpoCalculatorService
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
      shift      = (@period / 2) + 1

      return Array.new(@asset_values.size) if all_values.size < @period + shift

      closes  = all_values.map { |v| v.close.to_f }
      dpo_all = compute_dpo(closes, shift)
      Array.new(@asset_values.size) { |i| dpo_all[i + offset] }
    end

    def compute_dpo(closes, shift)
      dpo = Array.new(closes.size)
      closes.each_with_index do |_, i|
        next if i < @period - 1 || (i - shift).negative?

        window  = closes[(i - @period + 1)..i]
        sma     = window.sum / @period.to_f
        dpo[i]  = closes[i - shift] - sma
      end
      dpo
    end
  end
end
