# frozen_string_literal: true

module Indicators
  class SupertrendCalculatorService
    include Callable

    State = Struct.new(:prev_fub, :prev_flb, :trend, keyword_init: true)

    def initialize(asset_values:, warmup_values: [], params: {})
      @asset_values = asset_values
      @warmup_values = warmup_values
      @atr_period = params.fetch(:atr_period, 10).to_i
      @multiplier = params.fetch(:multiplier, 3.0).to_f
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      all_values = @warmup_values + @asset_values
      offset = @warmup_values.length
      return Array.new(@asset_values.size) if all_values.size < @atr_period

      atr_all = AtrCalculatorService.call(asset_values: all_values, period: @atr_period, warmup_values: [])[:value]
      st_all  = compute_supertrend(all_values, atr_all)
      st_all[offset..]
    end

    def compute_supertrend(values, atr_all)
      result = Array.new(values.size)
      state  = State.new(prev_fub: nil, prev_flb: nil, trend: nil)

      values.each_with_index do |bar, idx|
        next unless atr_all[idx]

        process_bar(values, atr_all, bar, idx, state, result)
      end

      result
    end

    def process_bar(values, atr_all, bar, idx, state, result)
      atr        = atr_all[idx]
      hl2        = (bar.high.to_f + bar.low.to_f) / 2.0
      prev_close = idx.positive? ? values[idx - 1].close.to_f : bar.close.to_f

      fub = compute_fub(hl2, atr, prev_close, state.prev_fub)
      flb = compute_flb(hl2, atr, prev_close, state.prev_flb)
      st  = next_supertrend(bar.close.to_f, fub, flb, state)

      result[idx]    = st
      state.prev_fub = fub
      state.prev_flb = flb
      state.trend    = st == flb ? :bullish : :bearish
    end

    def compute_fub(hl2, atr, prev_close, prev_fub)
      basic = hl2 + (@multiplier * atr)
      prev_fub.nil? || basic < prev_fub || prev_close > prev_fub ? basic : prev_fub
    end

    def compute_flb(hl2, atr, prev_close, prev_flb)
      basic = hl2 - (@multiplier * atr)
      prev_flb.nil? || basic > prev_flb || prev_close < prev_flb ? basic : prev_flb
    end

    def next_supertrend(close, fub, flb, state)
      if state.trend.nil? || state.trend == :bearish
        close > fub ? flb : fub
      else
        close < flb ? fub : flb
      end
    end
  end
end
