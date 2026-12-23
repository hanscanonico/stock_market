# frozen_string_literal: true

module Indicators
  class MassIndexCalculatorService
    include Callable
    include ExponentialSmoothing

    EMA_PERIOD = 9
    SUM_PERIOD = 25
    MIN_BARS   = (EMA_PERIOD * 2) + SUM_PERIOD - 1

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
      return Array.new(@asset_values.size) if all_values.size < MIN_BARS

      ratio  = compute_ema_ratio(all_values)
      mi     = rolling_sum_of(ratio, SUM_PERIOD)
      offset = @warmup_values.length
      mi[offset..]
    end

    def compute_ema_ratio(all_values)
      hl_ranges    = all_values.map { |v| v.high.to_f - v.low.to_f }
      single_ema   = ema(hl_ranges, EMA_PERIOD)
      double_ema   = ema(single_ema, EMA_PERIOD)

      single_ema.zip(double_ema).map do |e1, e2|
        e1 && e2 && !e2.zero? ? e1 / e2 : nil
      end
    end

    def rolling_sum_of(values, period)
      Array.new(values.size).tap do |result|
        values.each_with_index do |_, i|
          next if i < period - 1

          window = values[(i - period + 1)..i]
          result[i] = window.all? { |v| !v.nil? } ? window.sum : nil
        end
      end
    end
  end
end
