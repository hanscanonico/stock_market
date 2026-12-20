# frozen_string_literal: true

module Indicators
  class IchimokuCalculatorService
    include Callable

    DEFAULT_TENKAN  = 9
    DEFAULT_KIJUN   = 26
    DEFAULT_SENKOU_B = 52

    def initialize(asset_values:, warmup_values: [], params: {})
      @asset_values = asset_values
      @warmup_values = warmup_values
      @tenkan   = params.fetch(:tenkan, DEFAULT_TENKAN).to_i
      @kijun    = params.fetch(:kijun, DEFAULT_KIJUN).to_i
      @senkou_b = params.fetch(:senkou_b, DEFAULT_SENKOU_B).to_i
    end

    def call
      all_values = @warmup_values + @asset_values
      size   = @asset_values.size
      offset = @warmup_values.length

      return empty_result(size) if all_values.empty?

      compute_all(all_values, offset, size)
    end

    private

    def empty_result(size)
      { tenkan: Array.new(size), kijun: Array.new(size),
        senkou_a: Array.new(size), senkou_b: Array.new(size),
        chikou: Array.new(size) }
    end

    def compute_all(all_values, offset, size)
      highs  = all_values.map { |v| v.high.to_f }
      lows   = all_values.map { |v| v.low.to_f }
      closes = all_values.map { |v| v.close.to_f }
      total  = all_values.size

      tenkan_all   = midpoint_series(highs, lows, total, @tenkan)
      kijun_all    = midpoint_series(highs, lows, total, @kijun)
      senkou_b_all = midpoint_series(highs, lows, total, @senkou_b)

      {
        tenkan: slice(tenkan_all, offset, size),
        kijun: slice(kijun_all, offset, size),
        senkou_a: compute_senkou_a(tenkan_all, kijun_all, offset, size),
        senkou_b: compute_senkou_b(senkou_b_all, offset, size),
        chikou: compute_chikou(closes, offset, size)
      }
    end

    def midpoint_series(highs, lows, total, period)
      Array.new(total) do |i|
        next nil if i < period - 1

        window_h = highs[(i - period + 1)..i]
        window_l = lows[(i - period + 1)..i]
        (window_h.max + window_l.min) / 2.0
      end
    end

    def slice(series, offset, size)
      Array.new(size) { |i| series[i + offset] }
    end

    def compute_senkou_a(tenkan_all, kijun_all, offset, size)
      Array.new(size) do |i|
        src = i + offset - @kijun
        next nil if src.negative?

        t = tenkan_all[src]
        k = kijun_all[src]
        next nil if t.nil? || k.nil?

        (t + k) / 2.0
      end
    end

    def compute_senkou_b(senkou_b_all, offset, size)
      Array.new(size) do |i|
        src = i + offset - @kijun
        next nil if src.negative?

        senkou_b_all[src]
      end
    end

    def compute_chikou(closes, offset, size)
      Array.new(size) do |i|
        src = i + offset + @kijun
        src < closes.size ? closes[src] : nil
      end
    end
  end
end
