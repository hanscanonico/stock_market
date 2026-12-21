# frozen_string_literal: true

module Indicators
  class ParabolicSarCalculatorService
    include Callable

    DEFAULT_STEP = 0.02
    DEFAULT_MAX  = 0.2

    State = Struct.new(:bullish, :ep, :af, keyword_init: true)

    def initialize(asset_values:, warmup_values: [], params: {})
      @asset_values = asset_values
      @warmup_values = warmup_values
      @step = params.fetch(:step, DEFAULT_STEP).to_f
      @max  = params.fetch(:max, DEFAULT_MAX).to_f
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      all_values = @warmup_values + @asset_values
      return Array.new(@asset_values.size) if all_values.size < 2

      sar_all = compute_psar(all_values)
      offset = @warmup_values.length
      sar_all[offset..]
    end

    def compute_psar(values)
      highs = values.map { |v| v.high.to_f }
      lows  = values.map { |v| v.low.to_f }

      sar    = Array.new(values.size)
      state  = State.new(bullish: true, ep: highs[0], af: @step)
      sar[0] = lows[0]
      prev   = lows[0]

      (1...values.size).each do |idx|
        new_sar = advance_sar(prev, state, highs, lows, idx)
        sar[idx] = new_sar
        prev     = new_sar
      end

      sar
    end

    def advance_sar(prev, state, highs, lows, idx)
      raw = prev + (state.af * (state.ep - prev))
      if state.bullish
        new_sar = [raw, lows[idx - 1], lows[[idx - 2, 0].max]].min
        update_bullish(state, new_sar, highs, lows, idx)
      else
        new_sar = [raw, highs[idx - 1], highs[[idx - 2, 0].max]].max
        update_bearish(state, new_sar, highs, lows, idx)
      end
    end

    def update_bullish(state, sar, highs, lows, idx)
      return reverse(state, sar: [state.ep, highs[idx]].max, extreme: lows[idx]) if lows[idx] < sar

      if highs[idx] > state.ep
        state.ep = highs[idx]
        state.af = [state.af + @step, @max].min
      end
      sar
    end

    def update_bearish(state, sar, highs, lows, idx)
      return reverse(state, sar: [state.ep, lows[idx]].min, extreme: highs[idx]) if highs[idx] > sar

      if lows[idx] < state.ep
        state.ep = lows[idx]
        state.af = [state.af + @step, @max].min
      end
      sar
    end

    # Wilder: the new trend's first stop is the finished trend's extreme, its own extreme starts at this bar.
    def reverse(state, sar:, extreme:)
      state.bullish = !state.bullish
      state.ep      = extreme
      state.af      = @step
      sar
    end
  end
end
