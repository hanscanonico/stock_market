# frozen_string_literal: true

module Indicators
  class MacdCalculatorService
    include Callable

    FAST   = 12
    SLOW   = 26
    SIGNAL = 9

    MacdValue = Struct.new(:close)

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      fast = EmaCalculatorService.call(asset_values: @asset_values, period: FAST,
                                       warmup_values: @warmup_values).fetch(:value)
      slow = EmaCalculatorService.call(asset_values: @asset_values, period: SLOW,
                                       warmup_values: @warmup_values).fetch(:value)

      macd      = fast.zip(slow).map { |f, s| f && s ? f - s : nil }
      signal    = compute_signal(macd)
      histogram = macd.zip(signal).map { |m, sg| m && sg ? m - sg : nil }

      { macd: macd, signal: signal, histogram: histogram }
    end

    private

    def compute_signal(macd)
      non_nil_start = macd.index { |v| !v.nil? }
      return Array.new(macd.size) if non_nil_start.nil?

      non_nil_macd = macd[non_nil_start..]
      return Array.new(macd.size) if non_nil_macd.size < SIGNAL

      macd_structs   = non_nil_macd.map { |v| MacdValue.new(v) }
      signal_values  = EmaCalculatorService.call(asset_values: macd_structs, period: SIGNAL).fetch(:value)

      Array.new(non_nil_start) + signal_values
    end
  end
end
