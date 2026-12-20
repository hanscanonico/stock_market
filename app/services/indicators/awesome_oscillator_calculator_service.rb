# frozen_string_literal: true

module Indicators
  class AwesomeOscillatorCalculatorService
    include Callable

    FAST_PERIOD = 5
    SLOW_PERIOD = 34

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
      return Array.new(@asset_values.size) if all_values.size < SLOW_PERIOD

      ao_all = compute_ao(all_values)
      Array.new(@asset_values.size) { |i| ao_all[i + offset] }
    end

    def compute_ao(values)
      medians = values.map { |v| (v.high.to_f + v.low.to_f) / 2.0 }
      ao      = Array.new(values.size)

      values.each_with_index do |_, i|
        next if i < SLOW_PERIOD - 1

        fast_sma = medians[(i - FAST_PERIOD + 1)..i].sum / FAST_PERIOD.to_f
        slow_sma = medians[(i - SLOW_PERIOD + 1)..i].sum / SLOW_PERIOD.to_f
        ao[i]    = fast_sma - slow_sma
      end

      ao
    end
  end
end
