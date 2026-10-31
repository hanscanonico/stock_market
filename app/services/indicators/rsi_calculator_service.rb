# frozen_string_literal: true

module Indicators
  class RsiCalculatorService
    include Callable

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      warmup_closes = @warmup_values.map(&:close)
      actual_closes = @asset_values.map(&:close)
      all_closes = warmup_closes + actual_closes
      offset = warmup_closes.length

      return Array.new(actual_closes.size) if all_closes.size < @period + 1

      rsi_all = compute_rsi_series(all_closes)
      actual_closes.each_with_index.map { |_, i| rsi_all[i + offset] }
    end

    def compute_rsi_series(closes)
      rsi = Array.new(closes.size)
      diffs = closes.each_cons(2).map { |a, b| b - a }
      avg_gain, avg_loss = seed_averages(diffs)
      rsi[@period] = rsi_value(avg_gain, avg_loss)
      smooth_series(closes, rsi, avg_gain, avg_loss)
      rsi
    end

    def seed_averages(diffs)
      first = diffs[0, @period]
      gain = first.sum { |d| d.positive? ? d.to_f : 0.0 } / @period
      loss = first.sum { |d| d.negative? ? -d.to_f : 0.0 } / @period
      [gain, loss]
    end

    def smooth_series(closes, rsi, avg_gain, avg_loss)
      ((@period + 1)...closes.size).each do |j|
        diff = closes[j] - closes[j - 1]
        avg_gain = ((avg_gain * (@period - 1)) + (diff.positive? ? diff.to_f : 0.0)) / @period
        avg_loss = ((avg_loss * (@period - 1)) + (diff.negative? ? -diff.to_f : 0.0)) / @period
        rsi[j] = rsi_value(avg_gain, avg_loss)
      end
    end

    def rsi_value(avg_gain, avg_loss)
      return nil if avg_gain.zero? && avg_loss.zero?
      return 100.0 if avg_loss.zero?
      return 0.0 if avg_gain.zero?

      100.0 - (100.0 / (1.0 + (avg_gain / avg_loss)))
    end
  end
end
