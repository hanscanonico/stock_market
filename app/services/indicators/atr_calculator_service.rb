# frozen_string_literal: true

module Indicators
  class AtrCalculatorService
    include Callable

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      all_data = ohlc(@warmup_values) + ohlc(@asset_values)
      offset = @warmup_values.length
      return nil_result if all_data.size < @period

      atr = compute_atr(all_data)

      size = @asset_values.size
      { value: (0...size).map { |i| atr[i + offset] } }
    end

    private

    def nil_result
      { value: Array.new(@asset_values.size) }
    end

    def ohlc(values)
      values.map { |v| { high: v.high.to_f, low: v.low.to_f, close: v.close.to_f } }
    end

    def compute_atr(data)
      true_ranges = compute_tr(data)
      wilder_rma(true_ranges)
    end

    def compute_tr(data)
      Array.new(data.size).tap do |result|
        data.each_with_index do |bar, i|
          result[i] = if i.zero?
                        bar[:high] - bar[:low]
                      else
                        prev_close = data[i - 1][:close]
                        [
                          bar[:high] - bar[:low],
                          (bar[:high] - prev_close).abs,
                          (bar[:low]  - prev_close).abs
                        ].max
                      end
        end
      end
    end

    def wilder_rma(true_ranges)
      Array.new(true_ranges.size).tap do |result|
        seed_index = @period - 1
        next if seed_index >= true_ranges.size

        result[seed_index] = true_ranges[0..seed_index].sum / @period.to_f

        ((seed_index + 1)...true_ranges.size).each do |i|
          result[i] = ((result[i - 1] * (@period - 1)) + true_ranges[i]) / @period.to_f
        end
      end
    end
  end
end
